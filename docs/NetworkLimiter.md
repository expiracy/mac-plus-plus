# Network Limiter

Network Limiter is one of the pages of [mac++](../README.md)'s menu-bar dropdown. Installing, building and
releasing are in the README; this page is what Network Limiter does.

It holds everything the Mac downloads and uploads under a speed you set: on the networks you choose, on every
network, or on none. It changes by itself as the Mac moves between them.

## Using it

- **Install the helper**, once. macOS leaves speed limits to administrators, so a small background program
  sets them. *Install* on the page, or in *Settings › Network*, asks for your password.
- **Allow Location** if you'd like rules named after their Wi-Fi networks. Click *Allow* on the page, or in
  *Settings › Network*.
- **Limit a network.** Join it, click the *+* beside *Rules*, choose *This network*, and type its fastest
  download and upload in Mbps (8 Mbps is 1 MB a second). It has its Wi-Fi name already if Location is
  allowed; or type your own. Leave a speed empty for no limit that way.
- **Limit all networks.** Click the *+*, choose *All networks* and type the speeds.
- **Change a rule** with its switch, or point at it for its pencil and bin.
- **Switch it off** at the top of the page for no limits anywhere.

The line beside the switch says which network you're on and its limit now.

## When two rules fit

Only one rule works at a time. The page marks it *Active*. Of the rules that are switched on:

1. one for the network you're on beats one for *All networks*;
2. then the one you added last beats an older one.

Switch the winner off and the next one takes over. A network's rule with both speeds empty is an exception:
that network isn't limited even when all networks are.

## Good to know

- **A network is known by its router**, by its address and hardware address. The same router on a cable
  counts as the same network, and one with a separate router for each band or floor may need adding more
  than once.
- **Wi-Fi names are only labels.** macOS gives them only to apps allowed to use Location; mac++ never reads
  where you are, and limits work the same without. A rule takes its network's Wi-Fi name the next time
  the page is open on that network, and follows it if it changes. A name you type stays; empty the name
  while on that network to go back to the Wi-Fi's.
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
  "rules": [
    {
      "id": "6E0B1C1E-6B0E-4B0B-9C0E-3C7C7F6D1A11",
      "name": "Home",
      "router": { "address": "192.168.1.1", "hardwareAddress": "00:11:22:33:44:55" },
      "limit": { "downloadMbps": 5, "uploadMbps": 5 },
      "isEnabled": true
    },
    {
      "id": "0C2F6D0E-54B7-4D0B-8E0B-0F6C7B1F7A22",
      "name": "All networks",
      "limit": { "downloadMbps": 20, "uploadMbps": 10 },
      "isEnabled": true
    }
  ]
}
```

Rules are in the order they were added. One without a `router` is for all networks. A rule with
`"isNamedByHand": true` keeps its `name` whatever its Wi-Fi is called. Leave out `downloadMbps` or
`uploadMbps` for no limit that way. Files from before rules, with `networks`, `scope` and `allNetworks`, are
still read.

## How it works

The helper is a copy of mac++'s own program, run by `launchd` as an administrator
(`/Library/LaunchDaemons/com.jgray.mac-plus-plus.network-limiter.plist`). It limits with the traffic shaper
built into macOS: two `dnctl` pipes for each connection, and `pfctl` rules in an anchor of its own
(`com.apple/mac-plus-plus.network-limiter`), leaving the firewall's other rules alone. What it is doing is in
`/var/run/com.jgray.mac-plus-plus.network-limiter/status.json`, which the page reads.
