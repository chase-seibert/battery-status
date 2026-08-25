# Initial brainstorm

The project began with the supplied [Battery Board app plan](../Battery-Board-App-Plan.md): build a native, menu-bar-first macOS app that answers “What in my household needs charging?” while treating the timestamp and freshness of every reading as foundational data.

The first implementation is intentionally local-first. It validates readable battery sources on the Mac before adding CloudKit or companion apps.
