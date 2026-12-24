# BYOND link world

What the BYOND server runs once /vg/station plays on OpenDream. Everyone who joins, guests too,
is told where the game went. With a secret set, a player logged in to BYOND also gets a code
that proves their key, and redeems it on the OpenDream server to keep their key there.

## Running it

- Compile `tools/byond_link_world/byond_link_world.dme` instead of `vgstation13.dme`, and run
  `byond_link_world.dmb` on the BYOND server's usual port. It needs no DLLs and only reads files
  in its own folder, so it doesn't need `-trusted`.
- It answers the `ping`, `players` and `status` topics as vgstation13 does, so tools that
  watch the server keep working.
- It lists itself on the SS13 hub, as /vg/station.

## Link codes

Codes are only given when `tools/byond_link_world/config/byond_link_secret.txt` holds a secret
of 16 or more characters. The OpenDream server needs the same secret to check them. Don't set
it until the OpenDream server can redeem codes, or players get codes that do nothing.

A code is `<key>.<minute>.<signature>`. `key` is `url_encode(key)` with its periods as `%2E`.
`minute` is the last minute it works: `round(world.realtime / 600)`, written with
`num2text(minute, 10)`. `signature` is the first 12 characters of
`md5("<secret>|<key>|<minute>|<secret>")`. Codes last 15 minutes. Guests get none. The server
that redeems a code has to make sure each one is used only once.

While the game is still on BYOND too, vgstation13 gives the same codes with OOC > OpenDream-Link-Code
once its own `config/byond_link_secret.txt` holds the secret.
