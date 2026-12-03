extends RefCounted
## Mutable only by the controller while this attempt owns the presentation.
signal completed(outcome: StringName)

var id: int
var attempt: int
var origin: WeakRef
var origin_id: int
var subject: WeakRef
var kind: StringName
var character: StringName
var message: StringName
var is_fall: bool
var recover: Callable
var prepare: Callable
var play_death: Callable
var book_pose_frame := -1
var replacement: WeakRef
var outcome: StringName
var capture_msec := 0.0
var activated_msec := 0
var recovery_msec := 0
