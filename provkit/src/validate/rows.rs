//! The statements of one instance as rows of term numbers, and what each row
//! implies on its own.

use crate::{FormalAttr, Kind};

/// No row, no term.
pub(super) const NIL: u32 = u32::MAX;

/// The term of the placeholder `-` where it is a constant.
pub(super) const NONE: u32 = 0;

/// The position of the identifier, beside the argument positions.
pub(super) const ID: u8 = u8::MAX;

/// `n` as a row, term or node number.
pub(super) fn number(n: usize) -> u32 {
    match u32::try_from(n) {
        Ok(n) if n != NIL => n,
        _ => panic!("an instance holds fewer than 2^32 terms and statements"),
    }
}

/// `n` as an index.
pub(super) fn at(n: u32) -> usize {
    n as usize
}

/// One statement, or a usage or generation that a derivation implies.
#[derive(Clone, Copy, Debug)]
pub(super) struct Row {
    /// The term of the identifier. `NONE` for the four kinds without one.
    pub(super) id: u32,
    /// The terms of the arguments, in the order of [`Kind::formals`].
    pub(super) args: [u32; 5],
    /// The statement's position in the instance.
    pub(super) record: u32,
    /// The kind of the statement, or of the statement implied.
    pub(super) kind: Kind,
    /// Whether Inference 11 implies the row.
    pub(super) implied: bool,
}

impl Row {
    /// The term at `position`, which may be [`ID`].
    pub(super) fn term(&self, position: u8) -> u32 {
        if position == ID {
            self.id
        } else {
            self.args[usize::from(position)]
        }
    }

    /// The name of the argument at `position`, or `None` for the identifier.
    pub(super) fn argument(kind: Kind, position: u8) -> Option<FormalAttr> {
        kind.formals().get(usize::from(position)).copied()
    }

    /// The events the row states or implies on its own.
    ///
    /// The generation a communication implies (Inference 5) is left out: its
    /// entity is unknown, so it orders nothing beyond Constraint 35.
    pub(super) fn events(&self, mut event: impl FnMut(Role, u32, u8)) {
        let a = &self.args;
        let stated = if self.implied { 11 } else { 0 };
        match self.kind {
            Kind::Entity => {
                event(Role::Generation, self.id, 7);
                event(Role::Invalidation, self.id, 7);
            }
            Kind::Activity => {
                event(Role::Start, self.id, 8);
                event(Role::End, self.id, 8);
            }
            Kind::Generation => event(Role::Generation, a[0], stated),
            Kind::Invalidation => event(Role::Invalidation, a[0], stated),
            Kind::Usage => event(Role::Usage, self.id, stated),
            Kind::Start => {
                event(Role::Start, a[0], stated);
                event(Role::Generation, a[1], 9);
            }
            Kind::End => {
                event(Role::End, a[0], stated);
                event(Role::Generation, a[1], 10);
            }
            Kind::Attribution => event(Role::Generation, a[0], 13),
            _ => {}
        }
    }

    /// The terms Constraint 50 types as an entity (true) or an activity
    /// (false). The other three types matter to no constraint, except the
    /// empty collections, which are tracked apart.
    pub(super) fn types(&self, mut typed: impl FnMut(u8, bool)) {
        const ENTITY: bool = true;
        const ACTIVITY: bool = false;
        match self.kind {
            Kind::Entity => typed(ID, ENTITY),
            Kind::Activity => typed(ID, ACTIVITY),
            Kind::Generation | Kind::Invalidation => {
                typed(0, ENTITY);
                typed(1, ACTIVITY);
            }
            Kind::Usage => {
                typed(0, ACTIVITY);
                typed(1, ENTITY);
            }
            Kind::Communication => {
                typed(0, ACTIVITY);
                typed(1, ACTIVITY);
            }
            Kind::Start | Kind::End => {
                typed(0, ACTIVITY);
                typed(1, ENTITY);
                typed(2, ACTIVITY);
            }
            // The two derivation rules leave out the derivation that
            // Constraint 51 forbids, with a generation or usage and no
            // activity.
            Kind::Derivation => {
                let [_, _, activity, generation, usage] = self.args;
                if activity != NONE {
                    typed(2, ACTIVITY);
                }
                if activity != NONE || (generation == NONE && usage == NONE) {
                    typed(0, ENTITY);
                    typed(1, ENTITY);
                }
            }
            Kind::Attribution => typed(0, ENTITY),
            Kind::Association => {
                typed(0, ACTIVITY);
                typed(2, ENTITY);
            }
            Kind::Delegation => typed(2, ACTIVITY),
            Kind::Specialization | Kind::Alternate | Kind::Mention | Kind::Membership => {
                typed(0, ENTITY);
                typed(1, ENTITY);
            }
            _ => {}
        }
    }
}

/// The five event roles. An entity has one node for its generations and one
/// for its invalidations, an activity one for its starts and one for its
/// ends, and a usage one of its own. The value is the bit of the role.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
#[repr(u8)]
pub(super) enum Role {
    Generation = 1,
    Invalidation = 2,
    Start = 4,
    End = 8,
    Usage = 16,
}

/// The kinds with an identifier, which an influence may share (Inference 15).
pub(super) fn is_relation_with_id(kind: Kind) -> bool {
    in_constraint_53(kind) || matches!(kind, Kind::Influence | Kind::Derivation)
}

/// The nine relations of Constraint 53.
pub(super) fn in_constraint_53(kind: Kind) -> bool {
    matches!(
        kind,
        Kind::Usage
            | Kind::Generation
            | Kind::Invalidation
            | Kind::Start
            | Kind::End
            | Kind::Communication
            | Kind::Attribution
            | Kind::Association
            | Kind::Delegation
    )
}

/// The two argument positions that determine an event's identifier
/// (Constraints 24 to 27), or a mention (PROV-LINKS), with the number of the
/// constraint. A mention is determined by one position.
pub(super) fn event_key(kind: Kind) -> Option<(u8, u8, u8)> {
    match kind {
        Kind::Generation => Some((24, 0, 1)),
        Kind::Invalidation => Some((25, 0, 1)),
        Kind::Start => Some((26, 0, 2)),
        Kind::End => Some((27, 0, 2)),
        Kind::Mention => Some((0, 0, 0)),
        _ => None,
    }
}
