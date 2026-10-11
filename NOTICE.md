# Source provenance

Home and Chat UI, layout helpers, and their original tests were transferred from the independently developed iOS UI under apps/redesign/ios in the reference checkout on 2026-10-11. The reference repository distributes source under GNU AGPL v3; its license is preserved in LICENSE. Existing source attribution is retained. The later engine foundation adapts the upstream C declarations, Haskell RTS initialization settings, and pinned library setup script. Attribution is retained; the runtime and wire models are Hivee-owned. Compiled messaging engine source provenance is recorded by the setup manifest.

The messaging integration adapts the reference client’s invitation/contact/message protocol field mapping and command formats. Hivee owns its service, presentation models, storage mapping and lifecycle; it has no runtime or build reference to the original Swift client.
