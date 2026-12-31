extends RefCounted
## Ports and identity shared by the room, its answer and the lobby search.
## Several rooms on one computer take the next pair of ports.
const APP := "gunbound-recomp"
## Raise on any change to messages or match rules between equal versions.
const PROTOCOL := 3
const SEARCH := 27910
const GAME := 27930
const COUNT := 4
const PACKET_LIMIT := 16384
## The Administrator may send a whole battle state (zstd).
const STATE_LIMIT := 4 * 1024 * 1024
