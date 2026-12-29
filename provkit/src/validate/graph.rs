//! Cycles with a strict edge in a directed graph.
//!
//! A preorder with strict steps exists exactly when no cycle has a strict
//! edge, which is when both ends of every strict edge lie in different
//! strongly connected components. The components take linear time. Only when
//! some strict edge fails the test does a search for short cycles start, and
//! it runs within a budget that is linear in the size of the graph.

use super::rows::{NIL, at, number};

/// A directed graph under construction, with nodes `0..nodes`.
#[derive(Default)]
pub(super) struct Graph {
    nodes: usize,
    /// The two ends of each edge.
    edges: Vec<(u32, u32)>,
    strict: Vec<u32>,
    // Edges by the node they leave, once the graph is complete.
    offset: Vec<u32>,
    target: Vec<u32>,
    edge_at: Vec<u32>,
    /// Strict edges left out because a cycle that holds them was reported.
    removed: Vec<bool>,
    component: Vec<u32>,
    components: u32,
    // Scratch of the component search.
    index: Vec<u32>,
    low: Vec<u32>,
    /// The next position in `target` of each node being visited.
    cursor: Vec<u32>,
    open: Vec<u32>,
    path: Vec<u32>,
    // Scratch of the cycle search.
    reached_in: Vec<u32>,
    reached_by: Vec<u32>,
    searches: u32,
}

/// The cycles found, and whether the budget or the limit cut the search.
pub(super) struct Cycles {
    /// Each cycle as its edges in order, a strict one first.
    pub(super) cycles: Vec<Vec<u32>>,
    pub(super) truncated: bool,
}

/// Nodes of one component, with the strict edges inside it.
struct Region {
    nodes: Vec<u32>,
    strict: Vec<u32>,
}

impl Graph {
    pub(super) fn clear(&mut self, nodes: usize) {
        self.nodes = nodes;
        self.edges.clear();
        self.strict.clear();
        self.removed.clear();
    }

    /// Adds an edge and returns its number.
    pub(super) fn edge(&mut self, from: u32, to: u32, strict: bool) -> u32 {
        let n = number(self.edges.len());
        self.edges.push((from, to));
        if strict {
            self.strict.push(n);
        }
        n
    }

    /// Short cycles that each hold a strict edge. No two share a strict
    /// edge. The result is empty exactly when no such cycle exists.
    ///
    /// Within a component, the strict edges are tried in order as long as the
    /// component's budget lasts, and the shortest cycle through any of them
    /// is taken. Its strict edges are then left out and what remains of the
    /// component is searched again.
    pub(super) fn strict_cycles(&mut self, limit: usize) -> Cycles {
        let mut found = Cycles {
            cycles: Vec::new(),
            truncated: false,
        };
        if self.strict.is_empty() {
            return found;
        }
        self.index_edges();
        self.component.clear();
        self.component.resize(self.nodes, 0);
        self.index.clear();
        self.index.resize(self.nodes, 0);
        self.low.clear();
        self.low.resize(self.nodes, 0);
        self.cursor.clear();
        self.cursor.resize(self.nodes, 0);
        self.components = 1;
        self.split(0, 0..number(self.nodes));

        let strict = std::mem::take(&mut self.strict);
        let mut regions = self.regions(&strict, None);
        self.strict = strict;
        if regions.is_empty() {
            return found;
        }

        self.removed.resize(self.edges.len(), false);
        self.reached_in.clear();
        self.reached_in.resize(self.nodes, 0);
        self.reached_by.clear();
        self.reached_by.resize(self.nodes, NIL);
        self.searches = 0;
        let mut budget = 10_usize.saturating_mul(self.edges.len() + self.nodes) + 100_000;
        while let Some(region) = regions.pop() {
            if found.cycles.len() >= limit || budget == 0 {
                found.truncated = true;
                break;
            }
            let cycle = self.short_cycle(&region, &mut budget);
            for &edge in &cycle {
                if region.strict.binary_search(&edge).is_ok() {
                    self.removed[at(edge)] = true;
                }
            }
            found.cycles.push(cycle);
            let left: Vec<u32> = region
                .strict
                .iter()
                .copied()
                .filter(|&edge| !self.removed[at(edge)])
                .collect();
            if left.is_empty() {
                continue;
            }
            for &node in &region.nodes {
                self.index[at(node)] = 0;
            }
            let component = self.component[at(region.nodes[0])];
            let work = self.split(component, region.nodes.iter().copied());
            budget = budget.saturating_sub(work);
            regions.extend(self.regions(&left, Some(&region.nodes)));
        }
        found
    }

    /// Sorts the edges by the node they leave.
    fn index_edges(&mut self) {
        self.offset.clear();
        self.offset.resize(self.nodes + 1, 0);
        for &(from, _) in &self.edges {
            self.offset[at(from) + 1] += 1;
        }
        for i in 0..self.nodes {
            self.offset[i + 1] += self.offset[i];
        }
        self.target.clear();
        self.target.resize(self.edges.len(), 0);
        self.edge_at.clear();
        self.edge_at.resize(self.edges.len(), 0);
        // `offset[n]` runs to the end of the edges of `n`, then all move back.
        for (n, &(from, to)) in self.edges.iter().enumerate() {
            let place = self.offset[at(from)];
            self.offset[at(from)] += 1;
            self.target[at(place)] = to;
            self.edge_at[at(place)] = number(n);
        }
        for i in (1..=self.nodes).rev() {
            self.offset[i] = self.offset[i - 1];
        }
        self.offset[0] = 0;
    }

    fn is_removed(&self, place: u32) -> bool {
        !self.removed.is_empty() && self.removed[at(self.edge_at[at(place)])]
    }

    /// Tarjan's algorithm on the nodes of component `region`, with a stack of
    /// its own instead of recursion. Gives every node of `nodes` a new
    /// component and returns the number of edges seen. `index` has to be 0
    /// for the nodes.
    fn split(&mut self, region: u32, nodes: impl Iterator<Item = u32>) -> usize {
        let mut counter = 0;
        let mut seen = 0;
        for root in nodes {
            if self.index[at(root)] != 0 {
                continue;
            }
            counter += 1;
            self.enter(root, counter);
            while let Some(&node) = self.path.last() {
                let place = self.cursor[at(node)];
                if place < self.offset[at(node) + 1] {
                    self.cursor[at(node)] += 1;
                    seen += 1;
                    let next = self.target[at(place)];
                    // Finished nodes and other components have another number.
                    if self.component[at(next)] != region || self.is_removed(place) {
                        continue;
                    }
                    if self.index[at(next)] == 0 {
                        counter += 1;
                        self.enter(next, counter);
                    } else {
                        self.low[at(node)] = self.low[at(node)].min(self.index[at(next)]);
                    }
                    continue;
                }
                self.path.pop();
                let low = self.low[at(node)];
                if let Some(&before) = self.path.last() {
                    self.low[at(before)] = self.low[at(before)].min(low);
                }
                if low == self.index[at(node)] {
                    while let Some(member) = self.open.pop() {
                        self.component[at(member)] = self.components;
                        if member == node {
                            break;
                        }
                    }
                    self.components += 1;
                }
            }
        }
        seen
    }

    fn enter(&mut self, node: u32, counter: u32) {
        self.index[at(node)] = counter;
        self.low[at(node)] = counter;
        self.cursor[at(node)] = self.offset[at(node)];
        self.path.push(node);
        self.open.push(node);
    }

    /// The components that hold one of the edges `strict`, the first in the
    /// order of the edges last. `nodes` limits where to look for their nodes.
    fn regions(&self, strict: &[u32], nodes: Option<&[u32]>) -> Vec<Region> {
        let inside = |&edge: &u32| {
            let (from, to) = self.edges[at(edge)];
            self.component[at(from)] == self.component[at(to)]
        };
        let mut regions: Vec<Region> = Vec::new();
        let mut place = std::collections::HashMap::new();
        for edge in strict.iter().copied().filter(inside) {
            let component = self.component[at(self.edges[at(edge)].0)];
            let region = *place.entry(component).or_insert_with(|| {
                regions.push(Region {
                    nodes: Vec::new(),
                    strict: Vec::new(),
                });
                regions.len() - 1
            });
            regions[region].strict.push(edge);
        }
        if regions.is_empty() {
            return regions;
        }
        let mut sort = |node: u32| {
            if let Some(&region) = place.get(&self.component[at(node)]) {
                regions[region].nodes.push(node);
            }
        };
        match nodes {
            Some(nodes) => nodes.iter().copied().for_each(&mut sort),
            None => (0..number(self.nodes)).for_each(&mut sort),
        }
        regions.reverse();
        regions
    }

    /// The shortest cycle through one of the strict edges of `region`, among
    /// those that a share of `budget` allows to try. At least one is tried.
    fn short_cycle(&mut self, region: &Region, budget: &mut usize) -> Vec<u32> {
        let mut best: Vec<u32> = Vec::new();
        let mut share = *budget / 4;
        for &edge in &region.strict {
            let longest = if best.is_empty() {
                usize::MAX
            } else {
                best.len() - 1
            };
            let (cycle, work) = self.cycle_through(edge, longest);
            if let Some(cycle) = cycle {
                best = cycle;
            }
            *budget = budget.saturating_sub(work);
            share = share.saturating_sub(work);
            if share == 0 || best.len() == 1 {
                break;
            }
        }
        best
    }

    /// The shortest cycle through `edge` when it has at most `longest` edges,
    /// by a breadth-first search inside the component. Also the edges seen.
    fn cycle_through(&mut self, edge: u32, longest: usize) -> (Option<Vec<u32>>, usize) {
        let (goal, start) = self.edges[at(edge)];
        if start == goal {
            return (Some(vec![edge]), 1);
        }
        self.searches += 1;
        let search = self.searches;
        let component = self.component[at(start)];
        let mut work = 0;
        let mut queue = vec![start];
        self.reached_in[at(start)] = search;
        let mut level_end = 1;
        // Edges on the cycle once a node of the next level is reached.
        let mut length = 2;
        let mut next = 0;
        while next < queue.len() {
            if next == level_end {
                level_end = queue.len();
                length += 1;
            }
            if length > longest {
                return (None, work + 1);
            }
            let node = queue[next];
            next += 1;
            for place in self.offset[at(node)]..self.offset[at(node) + 1] {
                work += 1;
                let target = self.target[at(place)];
                if self.component[at(target)] != component
                    || self.reached_in[at(target)] == search
                    || self.is_removed(place)
                {
                    continue;
                }
                self.reached_in[at(target)] = search;
                self.reached_by[at(target)] = self.edge_at[at(place)];
                if target == goal {
                    let mut cycle = Vec::with_capacity(length);
                    let mut node = goal;
                    while node != start {
                        let edge = self.reached_by[at(node)];
                        cycle.push(edge);
                        node = self.edges[at(edge)].0;
                    }
                    cycle.push(edge);
                    cycle.reverse();
                    return (Some(cycle), work + 1);
                }
                queue.push(target);
            }
        }
        (None, work + 1)
    }
}
