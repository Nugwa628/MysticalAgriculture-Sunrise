//! Registers `mysticalagriculture:soulstone` (26.3 flat `OreConfiguration`, `block_match` targets only).

use crate::soulstone::{self, Draws, Ground, Placed};
use mod_api::{
    BlockKey, BlockState, BlockUpdateFlags, DatapackEntry, DatapackField, DatapackFieldKind,
    DatapackKeyKind, DatapackValue, DatapackVariant, FeatureContext, FeatureError, FeatureType,
    HeightmapType, Registrar,
};

/// The feature type's name in this mod's namespace.
const FEATURE_TYPE: &str = "soulstone";
/// The one target predicate the schema accepts.
const BLOCK_MATCH: &str = "minecraft:block_match";
/// The longest block state property name or value accepted.
const PROPERTY_TEXT: u32 = 256;

/// Register `mysticalagriculture:soulstone` with its config schema; a missing soulium ore block refuses the mod.
pub(crate) fn register(r: &mut dyn Registrar) {
    let soulium_ore = r.block_key(soulstone::SOULIUM_ORE);
    r.register_feature_type(FEATURE_TYPE, schema(), Soulstone { soulium_ore });
}

/// `OreConfiguration.CODEC`, flat: `size` 0..64, `discard_chance_on_air_exposure` 0..1 and the target list.
fn schema() -> Vec<DatapackField> {
    let property = || DatapackFieldKind::Text {
        max_len: PROPERTY_TEXT,
    };
    let target = DatapackFieldKind::Dispatch {
        key: "predicate_type".into(),
        variants: vec![DatapackVariant::new(
            BLOCK_MATCH,
            vec![DatapackField::required(
                "block",
                DatapackFieldKind::Identifier,
            )],
        )],
    };
    let state = DatapackFieldKind::Record {
        fields: vec![
            DatapackField::required("Name", DatapackFieldKind::Identifier),
            DatapackField::optional(
                "Properties",
                DatapackFieldKind::Map {
                    key: DatapackKeyKind::Text {
                        max_len: PROPERTY_TEXT,
                    },
                    value: Box::new(property()),
                },
            ),
        ],
    };
    vec![
        DatapackField::required("size", DatapackFieldKind::Int { min: 0, max: 64 }),
        DatapackField::required(
            "discard_chance_on_air_exposure",
            DatapackFieldKind::Float { min: 0.0, max: 1.0 },
        ),
        DatapackField::required(
            "targets",
            DatapackFieldKind::List {
                of: Box::new(DatapackFieldKind::Record {
                    fields: vec![
                        DatapackField::required("target", target),
                        DatapackField::required("state", state),
                    ],
                }),
                min_len: 0,
                max_len: None,
            },
        ),
    ]
}

/// A decoded configured feature, its ids still names.
#[derive(Debug, PartialEq)]
struct Config<'a> {
    size: i32,
    targets: Vec<Target<'a>>,
}

/// One `TargetBlockState`: the block the test matches and the state it places.
#[derive(Debug, PartialEq)]
struct Target<'a> {
    block: &'a str,
    state: &'a str,
    properties: Vec<(&'a str, &'a str)>,
}

/// Read the decoded entry; the schema already checked every shape, so an error here is a decoder mismatch.
fn read(entry: &DatapackEntry) -> Result<Config<'_>, String> {
    let size = entry
        .get("size")
        .and_then(DatapackValue::as_int)
        .and_then(|size| i32::try_from(size).ok())
        .ok_or("size was not decoded")?;
    let targets = entry
        .get("targets")
        .and_then(DatapackValue::as_list)
        .ok_or("targets were not decoded")?
        .iter()
        .map(read_target)
        .collect::<Result<_, _>>()?;
    Ok(Config { size, targets })
}

fn read_target(value: &DatapackValue) -> Result<Target<'_>, String> {
    let test = value.get("target").ok_or("a target has no test")?;
    match test.variant_id() {
        Some(BLOCK_MATCH) => {}
        other => return Err(format!("unsupported target predicate {other:?}")),
    }
    let block = test
        .get("block")
        .and_then(DatapackValue::as_text)
        .ok_or("a block_match has no block")?;
    let state = value.get("state").ok_or("a target has no state")?;
    let name = state
        .get("Name")
        .and_then(DatapackValue::as_text)
        .ok_or("a target state has no Name")?;
    let properties = state
        .get("Properties")
        .and_then(DatapackValue::as_map)
        .unwrap_or_default()
        .iter()
        .map(|(key, value)| {
            value
                .as_text()
                .map(|value| (key.as_str(), value))
                .ok_or_else(|| format!("property {key} of {name} is not text"))
        })
        .collect::<Result<_, _>>()?;
    Ok(Target {
        block,
        state: name,
        properties,
    })
}

fn refuse(message: impl Into<String>) -> FeatureError {
    FeatureError::new(std::io::Error::other(message.into()))
}

/// `SoulstoneFeature`: the soulium ore block resolved once at registration.
struct Soulstone {
    soulium_ore: BlockKey,
}

impl FeatureType for Soulstone {
    fn place(
        &self,
        context: &mut dyn FeatureContext,
        origin: [i32; 3],
    ) -> Result<bool, FeatureError> {
        let (size, targets) = {
            let config = read(context.config()).map_err(refuse)?;
            let metadata = context.metadata();
            let targets = config
                .targets
                .iter()
                .map(|target| {
                    let key = |id: &str| {
                        metadata
                            .key(id)
                            .ok_or_else(|| refuse(format!("{FEATURE_TYPE}: unknown block {id}")))
                    };
                    let block = key(target.block)?;
                    let state = context.state_with(key(target.state)?, &target.properties);
                    Ok((block, state))
                })
                .collect::<Result<Vec<_>, FeatureError>>()?;
            (config.size, targets)
        };
        let soulium = context.state(self.soulium_ore);
        let mut site = Site {
            context,
            targets: &targets,
            soulium,
        };
        Ok(soulstone::blob(&mut site, origin, size))
    }
}

/// The level a placement sees, with its resolved targets.
struct Site<'a> {
    context: &'a mut dyn FeatureContext,
    targets: &'a [(BlockKey, BlockState)],
    soulium: BlockState,
}

impl Draws for Site<'_> {
    fn next_float(&mut self) -> f32 {
        self.context.random().next_float()
    }

    fn next_int_bound(&mut self, bound: i32) -> i32 {
        self.context.random().next_int_bound(bound)
    }

    fn next_double(&mut self) -> f64 {
        self.context.random().next_double()
    }
}

impl Ground for Site<'_> {
    type State = BlockState;

    fn surface(&mut self, x: i32, z: i32) -> Option<i32> {
        self.context.height(HeightmapType::OceanFloorWg, x, z)
    }

    fn target(&mut self, pos: [i32; 3]) -> Option<BlockState> {
        let block = self.context.block(pos)?.block();
        self.targets
            .iter()
            .find(|(target, _)| *target == block)
            .map(|(_, state)| *state)
    }

    fn place(&mut self, pos: [i32; 3], block: Placed<BlockState>) {
        let state = match block {
            Placed::Soulium => self.soulium,
            Placed::Target(state) => state,
        };
        self.context
            .set_block(pos, state, BlockUpdateFlags::CLIENTS);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn text(value: &str) -> DatapackValue {
        DatapackValue::Text(value.into())
    }

    /// The entry the decoder gives for the carried `soulstone.json` (flat, 26.3's form).
    fn carried(properties: DatapackValue) -> DatapackEntry {
        DatapackEntry {
            values: vec![
                ("size".into(), DatapackValue::Int(64)),
                (
                    "discard_chance_on_air_exposure".into(),
                    DatapackValue::Float(0.0),
                ),
                (
                    "targets".into(),
                    DatapackValue::List(vec![DatapackValue::Record(vec![
                        (
                            "target".into(),
                            DatapackValue::Variant {
                                id: BLOCK_MATCH.into(),
                                fields: vec![("block".into(), text("minecraft:netherrack"))],
                            },
                        ),
                        (
                            "state".into(),
                            DatapackValue::Record(vec![
                                ("Name".into(), text("mysticalagriculture:soulstone")),
                                ("Properties".into(), properties),
                            ]),
                        ),
                    ])]),
                ),
            ],
        }
    }

    #[test]
    fn the_carried_config_reads_as_upstream_wrote_it() {
        assert_eq!(
            read(&carried(DatapackValue::Absent)),
            Ok(Config {
                size: 64,
                targets: vec![Target {
                    block: "minecraft:netherrack",
                    state: "mysticalagriculture:soulstone",
                    properties: vec![],
                }],
            })
        );
    }

    #[test]
    fn state_properties_are_read_in_file_order() {
        let properties = DatapackValue::Map(vec![
            ("axis".into(), text("y")),
            ("lit".into(), text("true")),
        ]);
        let entry = carried(properties);
        let config = read(&entry).unwrap();
        assert_eq!(
            config.targets[0].properties,
            [("axis", "y"), ("lit", "true")]
        );
    }

    #[test]
    fn a_predicate_other_than_block_match_is_refused() {
        let mut entry = carried(DatapackValue::Absent);
        let DatapackValue::List(targets) = &mut entry.values[2].1 else {
            unreachable!()
        };
        let DatapackValue::Record(fields) = &mut targets[0] else {
            unreachable!()
        };
        fields[0].1 = DatapackValue::Variant {
            id: "minecraft:tag_match".into(),
            fields: vec![("tag".into(), text("minecraft:base_stone_nether"))],
        };
        assert!(read(&entry).unwrap_err().contains("minecraft:tag_match"));
    }

    #[test]
    fn the_schema_is_upstreams_ore_configuration() {
        let schema = schema();
        let names: Vec<_> = schema.iter().map(|field| field.name.as_str()).collect();
        assert_eq!(names, ["size", "discard_chance_on_air_exposure", "targets"]);
        assert_eq!(schema[0].kind, DatapackFieldKind::Int { min: 0, max: 64 });
        assert_eq!(
            schema[1].kind,
            DatapackFieldKind::Float { min: 0.0, max: 1.0 }
        );
        assert!(schema.iter().all(|field| field.default.is_none()));
    }

    #[test]
    fn the_target_dispatch_has_only_block_match() {
        let schema = schema();
        let DatapackFieldKind::List { of, .. } = &schema[2].kind else {
            panic!("targets is not a list")
        };
        let DatapackFieldKind::Record { fields } = of.as_ref() else {
            panic!("a target is not a record")
        };
        let DatapackFieldKind::Dispatch { key, variants } = &fields[0].kind else {
            panic!("a target test is not a dispatch")
        };
        assert_eq!(key, "predicate_type");
        let ids: Vec<_> = variants.iter().map(|variant| variant.id.as_str()).collect();
        assert_eq!(ids, [BLOCK_MATCH]);
        assert_eq!(fields[1].name, "state");
    }
}
