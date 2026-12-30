# Network Limiter

Network Limiter is one of the pages of [mac++](../README.md)'s menu-bar dropdown. Installing, building and
releasing are in the README; this page is what Network Limiter does.

It holds everything the Mac downloads and uploads under a speed you set: on the networks you list, on every
network, or on none. It changes by itself as the Mac moves between them.

## Using it

- **Install the helper**, once. macOS leaves speed limits to administrators, so a small background program
  sets them. *Install* on the page, or in *Settings › Network*, asks for your password.
- **Add a network.** Join it, click *+ Add* beside *Networks*, give it a name and type its fastest download
  and upload in Mbps (8 Mbps is 1 MB a second). Leave one empty for no limit that way. Each network has a
  switch, a pencil and a bin.
- **Choose where it applies.** *Networks listed* limits only the networks in the list that are switched on.
  *All networks* also limits every other one, at the speed beside *Every other network*.
- **Switch it off** at the top of the page for no limits anywhere.

The line beside the main switch says which network you're on and its limit now.

## Good to know

- **A network is known by its router**, by its address and hardware address. macOS keeps Wi-Fi names from
  apps that don't have your location, so mac++ doesn't ask for it: you name the network yourself. The same
  router on a cable counts as the same network, and one with a separate router for each band or floor may
  need adding more than once.
- **The limit is the whole Mac's**, shared by all its apps. It covers what crosses the Mac's network
  connection, so traffic to other devices at home counts too.
- **The helper runs without mac++.** Limits stay while mac++ is closed, and come back when the Mac starts.
- **It checks itself** every 30 seconds and puts its limits back if something else cleared them.
- **Remove the helper before deleting mac++**: *Settings › Network › Remove* lifts the limits and deletes it.

## The settings file

`~/Library/Application Support/NetworkLimiter/config.json`. The helper picks up a change as soon as it's
saved, and keeps the last good settings while the file can't be read.

```json
{
  "isEnabled": true,
  "scope": "chosen",
  "allNetworks": { "downloadMbps": 20, "uploadMbps": 10 },
  "networks": [
    {
      "id": "6E0B1C1E-6B0E-4B0B-9C0E-3C7C7F6D1A11",
      "name": "Home",
      "router": { "address": "192.168.1.1", "hardwareAddress": "00:11:22:33:44:55" },
      "limit": { "downloadMbps": 5, "uploadMbps": 5 },
      "isEnabled": true
    }
  ]
}
```

`scope` is `chosen` (networks listed) or `all`. Leave out `downloadMbps` or `uploadMbps` for no limit that way.

## How it works

The helper is a copy of mac++'s own program, run by `launchd` as an administrator
(`/Library/LaunchDaemons/com.jgray.mac-plus-plus.network-limiter.plist`). It limits with the traffic shaper
built into macOS: two `dnctl` pipes for each connection, and `pfctl` rules in an anchor of its own
(`com.apple/mac-plus-plus.network-limiter`), leaving the firewall's other rules alone. What it is doing is in
`/var/run/com.jgray.mac-plus-plus.network-limiter/status.json`, which the page reads.
