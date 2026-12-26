# CarPlay design preview

Draft only, based on commit `9900626`. No native CarPlay implementation.

- `preview.html`: self-contained interactive concept with five example states, a static vehicle thumbnail, and home/detail navigation. The optional parked Quick Scan flow is specified in the DD but is not represented as an enabled action in this read-only preview. Open with `open -a Safari artifacts/carplay-design/preview.html` from the repository.
- `carplay-concept.png`: static overview and saved-assessment design board. Visually inspected for readability and clipping.
- `render_concept.py`: reproduces the board using Python/Pillow and macOS Arial fonts.

The board is an illustration, not a simulator screenshot. Fictional data and system chrome illustrate hierarchy; Apple templates determine final layout. Browser automation was unavailable; HTML interactions have not been verified in an automated browser session. Safari was opened for user review. No iOS or CarPlay runtime tests were run for this documentation-only proposal.

Product and architecture reviews cover template mapping, retained evidence semantics, saved age and connection independence. Apple driving-task eligibility, native runtime testing and physical head-unit validation remain open. See [DD proposal](../../documents/DD/CarPlay_Proposal.md) and [architecture/test plan](../../documents/Impl/CarPlay_Design_Notes.md).
