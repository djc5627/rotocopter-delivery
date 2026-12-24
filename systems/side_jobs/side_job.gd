class_name SideJob
extends RefCounted
## The side jobs' ids and group names (see SideJobs). A script of their own, which uses no
## other: a pond, a tree or RunState can name a job without loading the whole board, which
## would load itself. [b]Those must use this, never SideJobs.[/b] Never instanced.

## The board's SideJobs node is in it.
const GROUP := &"side_jobs"
## The places that set themselves up for the day's jobs (set_todays_jobs()).
const PLACES := &"side_job_places"

const GUARD := &"guard"
const BIG_FISH := &"big_fish"
const OLD_TREE := &"old_tree"
const RAIDER := &"raider"
## The jobs that take turns, before the run's seed shuffles them (RunState.job_order()).
const TAKE_TURNS: Array[StringName] = [BIG_FISH, OLD_TREE, RAIDER]
## The jobs that exist so far. The raider stands in for one that doesn't
## (RunState.todays_jobs()). Goes once all four do.
const BUILT: Array[StringName] = [GUARD, RAIDER]
