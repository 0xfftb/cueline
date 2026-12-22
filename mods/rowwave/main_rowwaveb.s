! SPDX-License-Identifier: Apache-2.0
!
! rowwave, UI side: after the browse list parser FUN_084C958C has filled the
! nine row slots (S = 0x0B5434EC + n*0x220; slot 0 is the title, 1-8 the
! rows), every TRACK row gets our own 80x28 RGB565 "artwork" bitmap, in which
! the TchAud task (main_touchaudio.s, row_waves) draws the track's waveform
! preview. The packer FUN_0838EEE0 then sends our bitmap instead of the JPEG
! thumbnail or the clear message (grey disc), with or without artwork.
!
! Per row n (1-8): the track id comes from the DB task's cache of the visible
! rows (*0x09437CD0 + 0x124E0 + side*0xACC: count, then rows of 0x114 bytes:
! +0 track id, +4 icon, low byte 0x2F for a track; +0x14 the text). It is
! published in the table at 0x081F0000 (want[n] at +0x10); the task draws it
! into buffer n (0x081E0000 + (n-1)*0x1180) and sets done[n] (+0x34). The row
! slot points at the buffer (S+0x20 small, S+0x24 big = a shared black one,
! S+0x1C has_art), its ArtReq entry (0x0B543438 + n*20: state, key[8],
! small, big) goes to state 3 so no JPEG is requested and re-parses keep our
! pointers, and S+0x0C bit 1 / side byte bit 0x10 ask the packer to send it.
!
! Hook on both parser calls (0x084EB2D6, 0x084EBA64): runs after the parser
! returns. May clobber r0-r7; saves pr (it calls rw_bufof).

	.include "layout.inc"

	.equ	T_MAGIC, 0x00
	.equ	T_WANT, 0x10		! want[n], n = 0-8 (0 unused)
	.equ	T_DONE, 0x34		! done[n]
	.equ	T_RETRY, 0x58		! retry[n], fila gris fix (free +0x58..+0x7B, before meta +0x100)
	.equ	T_REQ, 0xB0		! req_gen[9] (+0xB0..+0xD3), bumped on every row reassignment
	.equ	T_SIG, 0xDC		! row_sig[9] (+0xDC..+0xFF), UI mode + title fingerprint

	.equ	T_ROWS, 0x04		! address of the list's cache row 0
	.equ	T_CNT, 0x08		! rows in that cache
	.equ	T_REENTER, 0x0C		! 1 = left browse; force resend on next browse entry

	.text
rowwave:
	sts.l	pr,@-r15		! (rw_bufof is called with bsr)
	mov.l	rw_mode,r1		! (the rows stay CDJ-3000 style with the mods
					! off: the cell's shape is a static GUI poke)
	mov.l	@r1,r0
	cmp/eq	#2,r0			! browse screens only
	bt	1f
	cmp/eq	#3,r0
	bt	1f
	mov.l	rw_tab,r7		! left browse (Player / INFO / Utility): force resend on return
	mov.l	@(T_MAGIC,r7),r0
	mov.l	rw_magic,r1
	cmp/eq	r1,r0
	bf	rw_ex0
	mov	#1,r0
	mov.l	r0,@(T_REENTER,r7)
rw_ex0:	bra	rw_ret
	nop
1:	mov.l	rw_tab,r7		! r7 = table
	mov.l	@(T_MAGIC,r7),r0
	mov.l	rw_magic,r1
	cmp/eq	r1,r0
	bt	2f
	mov	#0,r0			! first time: clear the table, black big
	mov	r7,r2
	mov	#31,r3			! 31 words: incluye retry[9] +0x58..+0x7B (fila gris fix)
3:	mov.l	r0,@r2
	dt	r3
	bf/s	3b
	add	#4,r2
	mov	r7,r2			! clear +0xB0..+0xFF (T_REQ[0..8], snap, resok, T_SIG[0..8]) without touching +0x90..+0xAC
	mov.w	rw_reqo2,r3
	add	r3,r2
	mov	#20,r3
3:	mov.l	r0,@r2
	dt	r3
	bf/s	3b
	add	#4,r2
	mov.l	rw_big,r2
	mov.w	rw_bigw,r3
3:	mov.l	r0,@r2
	dt	r3
	bf/s	3b
	add	#4,r2
	mov.l	r1,@(T_MAGIC,r7)
2:	mov.l	rw_db,r1		! the DB task's context
	mov.l	@r1,r1
	tst	r1,r1
	bt	rw_unk
	mov.l	rw_slot1,r2		! slot 1's title length (S+0x28) and UTF-16 chars (S+0x2A..)
	add	#0x28,r2
	mov.l	rw_mode,r4		! V3rc3: on the TAG LIST only its own cache (below)
	mov.l	@r4,r0
	cmp/eq	#3,r0
	bt	7f
	mov.l	@(4,r1),r6		! active source medium from DBctx + 4 (0=LINK, 1=USB, 2=SD, 3=disc, 4=dev; stock 0x082574E8)
	mov.l	rw_cache,r0
	add	r0,r1			! r1 = DBctx + 0x124E0 (cache array base)
	mov	#7,r0
	cmp/hi	r0,r6			! active slot in 0..7?
	bt	rw_unk
	mov.w	rw_acc1,r0
	mulu.w	r0,r6
	sts	macl,r6			! r6 = active_slot * 0xACC
	add	r6,r1			! r1 = active medium's row cache
	bsr	rw_tmatch		! T = active cache matches slot 1 (up to 4 UTF-16 chars)
	nop
	bt	6f
	bra	rw_unk
	nop
	.p2align 1
rw_acc1:	.word 0xACC
7:	mov.l	rw_tagc,r0		! V3rc3: TAG LIST (class 3) own cache (DBctx + 0x17F94)
	add	r0,r1
	bsr	rw_tmatch
	nop
	bt	6f
rw_unk:	mov	#8,r6			! unrecognized/null list: clear stale T_WANT/T_DONE[1..8], bump T_REQ[1..8], arm T_REENTER
	mov	r7,r4
	add	#(T_WANT + 4),r4
	mov	r7,r2
	mov.w	rw_reqo2,r0
	add	r0,r2
	add	#4,r2
	mov	#0,r3
0:	mov.l	r3,@r4
	mov.l	r3,@(0x24,r4)		! T_DONE[n] = 0 (T_DONE - T_WANT = 0x24)
	mov.l	@r2,r0
	add	#1,r0
	mov.l	r0,@r2
	add	#4,r2
	dt	r6
	bf/s	0b
	add	#4,r4
	mov	#1,r0
	mov.l	r0,@(T_REENTER,r7)
	bra	rw_ret			! neither: not a list we know
	nop
	.p2align 1
rw_bigw:	.word 0x6660 / 4
rw_reqo2:	.word T_REQ
	.p2align 1
6:	mov.l	@r1,r0
	mov.l	r0,@(T_CNT,r7)
	add	#4,r1
	mov.l	r1,@(T_ROWS,r7)
	mov.l	rw_slot1,r2		! r2 = S
	mov.l	rw_ent1,r3		! r3 = ArtReq entry
	mov	#1,r4			! r4 = n
	mov	#0,r5			! r5 bit0 = anything changed, bit1 = forced re-entry refresh
	mov.l	@(T_REENTER,r7),r0
	tst	r0,r0
	bt	rw_row
	mov	#0,r0
	mov.l	r0,@(T_REENTER,r7)
	mov	#2,r5
rw_row:
	mov.l	rw_tab,r7
	mov	r4,r6			! r6 = cache row n-1
	add	#-1,r6
	mov.w	rw_114a,r0
	mulu.w	r0,r6
	sts	macl,r6
	mov.l	@(T_ROWS,r7),r0
	add	r0,r6
	mov	r2,r0
	add	#0x28,r0
	mov.w	@r0,r0			! no text: an empty row
	tst	r0,r0
	bt	rw_none
	mov.l	@(T_CNT,r7),r0		! beyond the cache
	cmp/gt	r0,r4
	bt	rw_none
	mov.b	@(4,r6),r0		! a track row? accept all 10 stock FUN_0828041A track icon
	bsr	rw_trkid		! codes (0x04 plain auto-load off, 0x2F auto-load on, 0x5A
	extu.b	r0,r0			! loaded here, 0x5B/0x60 other deck, 0x0C/0x31/0x5C/0x5D/0x61)
	bf	rw_none
rw_icokb:
	mov.l	@r6,r6			! r6 = track id
	tst	r6,r6
	bt	rw_none
	mov	r4,r1			! r7 = &want[n]
	shll2	r1
	add	r1,r7
	bsr	rw_sig			! r0 = 32-bit FNV-1a fingerprint (UI mode + full title up to 0xCF chars)
	nop
	mov.l	r0,@-r15		! @r15 = new sig
	mov.l	@(T_WANT,r7),r0
	cmp/eq	r6,r0
	bf	61f
	mov.w	rw_sigo,r0
	mov.l	@(r0,r7),r1		! previous T_SIG[n]
	mov.l	@r15,r0			! new sig
	cmp/eq	r1,r0
	bf	61f
	bra	7f			! both track id AND mode/title fingerprint unchanged
	add	#4,r15			! pop sig
	.p2align 1
rw_114a:	.word 0x114
61:	mov.w	rw_reqo,r0		! seqlock start: bump T_REQ[n] BEFORE changing state (invalidates in-flight TchAud)
	mov.l	@(r0,r7),r1
	add	#1,r1
	mov.l	r1,@(r0,r7)
	mov	#0,r1			! invalidate T_DONE[n] and T_RETRY[n] before publishing new T_WANT[n]
	mov.l	r1,@(T_DONE,r7)
	mov	r7,r0
	add	#T_RETRY,r0
	mov.l	r1,@r0
	mov.l	r6,@(T_WANT,r7)		! a new track on this row
	mov.l	@r15+,r1		! pop new sig
	mov.w	rw_sigo,r0
	mov.l	r1,@(r0,r7)		! store T_SIG[n]
	mov.w	rw_reqo,r0		! seqlock end: bump T_REQ[n] again (catches any TchAud snapshot mid-transition)
	mov.l	@(r0,r7),r1
	add	#1,r1
	mov.l	r1,@(r0,r7)
	mov	#-1,r0			! force reapply below (points small -> immutable all-zero RAMB+0x9000 until drawn!)
	mov.l	r0,@r3
7:	bsr	rw_bufof		! r0 = RAMB_buf(n) (clobbers r1)
	nop
	mov	r0,r6
	mov.l	@(T_DONE,r7),r0		! drawn & latched for this track?
	mov.l	@(T_WANT,r7),r1
	cmp/eq	r1,r0
	bt	70f
	mov.l	@r3,r0			! unchanged track with in-flight retry preview from rv_send?
	cmp/eq	#3,r0
	bf	72f
	mov.l	@(12,r3),r1
	cmp/eq	r6,r1
	bt	70f
72:	mov.l	rw_big,r6		! not drawn yet: point small -> immutable all-zero RAMB+0x9000 (never races RAMB_buf)
70:	mov	r5,r0			! forced re-entry refresh?
	tst	#2,r0
	bf	71f
	mov.l	@r3,r0			! our state already applied?
	cmp/eq	#3,r0
	bf	71f
	mov.l	@(12,r3),r1		! ArtReq.small == our buffer?
	cmp/eq	r6,r1
	bf	71f
	mov.l	rw_big,r0		! ArtReq.big == shared black big?
	mov.l	@(16,r3),r1
	cmp/eq	r0,r1
	bf	71f
	mov	r2,r7
	add	#0x20,r7
	mov.l	@r7,r1			! S+0x20 small == our buffer?
	cmp/eq	r6,r1
	bf	71f
	mov.l	@(4,r7),r1		! S+0x24 big == shared black big?
	cmp/eq	r0,r1
	bf	71f
	mov	r2,r7
	add	#0x1c,r7
	mov.l	@r7,r1			! S+0x1C has_art != 0?
	tst	r1,r1
	bf	rw_next
71:	mov	#3,r0
	mov.l	r0,@r3
	mov.l	r6,@(12,r3)		! entry small
	mov	r2,r7
	add	#0x20,r7
	mov.l	r6,@r7			! S+0x20 small
	mov.l	rw_big,r0
	mov.l	r0,@(16,r3)		! entry big
	mov.l	r0,@(4,r7)		! S+0x24 big
	mov	r2,r7
	add	#0x1c,r7
	mov	#1,r0
	mov.l	r0,@r7			! S+0x1C has_art
	mov	r2,r7
	add	#0x0c,r7
	mov.b	@r7,r0
	or	#2,r0
	mov.b	r0,@r7			! S+0x0C bit 1: send the artwork
	mov	r5,r0
	or	#1,r0
	mov	r0,r5
	bra	rw_next
	nop
rw_none:
	mov	r4,r1			! not ours: clear want/done & bump T_REQ[n] if previously a track row
	shll2	r1
	add	r1,r7
	mov.l	@(T_WANT,r7),r0
	tst	r0,r0
	bt	rw_next
	mov.w	rw_reqo,r0
	mov.l	@(r0,r7),r1
	add	#1,r1
	mov.l	r1,@(r0,r7)
	mov	#0,r1
	mov.l	r1,@(T_DONE,r7)
	mov.l	r1,@(T_WANT,r7)
	mov.w	rw_sigo,r0
	mov.l	r1,@(r0,r7)
	mov.w	rw_reqo,r0
	mov.l	@(r0,r7),r1
	add	#1,r1
	mov.l	r1,@(r0,r7)
rw_next:
	mov.w	rw_220,r0
	add	r0,r2
	add	#20,r3
	add	#1,r4
	mov	#9,r0
	cmp/hs	r0,r4
	bf	rw_row
	mov.l	rw_slot1,r2		! each drawn row's right-hand text after its
	mov	#1,r4			! title (slot text + 0x1A0; the parse has
6:	mov.l	rw_tab,r7		! just cleared it)
	mov	r4,r0
	shll2	r0
	add	r0,r7
	mov.l	@(T_WANT,r7),r0
	tst	r0,r0
	bt	8f
	mov.l	@(T_DONE,r7),r1
	cmp/eq	r0,r1
	bf	8f
	mov	r2,r0
	add	#0x28,r0
	mov.w	@r0,r0			! title length
	extu.w	r0,r0
	mov.w	rw_cf,r1
	cmp/hs	r1,r0
	bt	8f
	mov	r4,r0			! the text: 0x081F0100 + n * 0x60
	mov	#0x60,r1
	mulu.w	r1,r0
	sts	macl,r6
	mov.l	rw_meta,r1
	add	r1,r6
	mov.w	rw_1ca,r7
	add	r2,r7
	mov	#42,r3			! mp3reset: at most 41 characters + the 0, and
	mov	#-1,r1			! 0xFFFF (a text never written: RAMB is 0xFF from
	extu.w	r1,r1			! the image) ends it -- unbounded it ran ~64 KB
7:	mov.w	@r6+,r0
	extu.w	r0,r0
	cmp/eq	r1,r0
	bf	1f
	mov	#0,r0
1:	dt	r3
	bf	3f
	mov	#0,r0
3:	mov.w	r0,@r7
	tst	r0,r0
	bf/s	7b
	add	#2,r7
8:	mov.w	rw_220,r0
	add	r0,r2
	add	#1,r4
	mov	#9,r0
	cmp/hs	r0,r4
	bf	6b
	mov	r5,r0
	tst	#1,r0
	bt	rw_ret
	mov.l	rw_side,r1		! side 0: artwork changed
	mov.b	@r1,r0
	or	#0x10,r0
	mov.b	r0,@r1
rw_ret:
	lds.l	@r15+,pr
	rts
	nop

! rw_tmatch: r1 = DB cache {count, rows}, r2 = slot1+0x28 {u16 len, u16 text[]}.
! Returns T=1 if count in 1..9, len > 0, and first min(len, 4) UTF-16 chars match row 0.
! Clobbers r0, r3, r4, r5. Preserves r1, r2, r6, r7.
rw_tmatch:
	mov.l	@r1,r0
	tst	r0,r0
	bt	1f
	mov	#9,r4
	cmp/hi	r4,r0
	bt	1f
	mov.w	@r2,r0
	extu.w	r0,r3
	tst	r3,r3
	bt	1f
	mov	#4,r4
	cmp/hi	r4,r3
	bf	2f
	mov	#4,r3
2:	mov	r1,r4
	add	#0x18,r4		! row 0 text (+4 +0x14)
	mov	r2,r5
	add	#2,r5			! slot 1 text (+0x2A)
3:	mov.w	@r4+,r0
	mov.w	@r5+,r2
	cmp/eq	r2,r0
	bf	4f
	dt	r3
	bf	3b
	mov.l	rw_slot1,r2		! restore r2 = slot1 + 0x28
	add	#0x28,r2
	rts
	sett
4:	mov.l	rw_slot1,r2
	add	#0x28,r2
1:	rts
	clrt

! rw_sig: full-title FNV-1a 32-bit identity fingerprint from UI screen mode + row S title
! (length + all UTF-16 chars up to 0xCF). In: r2 = UI slot S. Out: r0 = fingerprint. Preserves r2..r14.
rw_sig:
	mov.l	r3,@-r15
	mov.l	r4,@-r15
	mov.l	r5,@-r15
	mov.l	rw_fnvb,r4		! FNV-1a 32-bit offset basis
	mov.l	rw_fnvp,r3		! FNV-1a 32-bit prime
	mov.l	rw_mode,r1
	mov.l	@r1,r0			! UI screen mode (2 = browse, 3 = TAG LIST)
	xor	r0,r4
	mul.l	r3,r4
	sts	macl,r4
	mov	r2,r5
	add	#0x28,r5		! S+0x28: u16 title len
	mov.w	@r5+,r1
	extu.w	r1,r1
	xor	r1,r4
	mul.l	r3,r4
	sts	macl,r4
	tst	r1,r1
	bt	2f
	mov.w	rw_cf,r0		! cap at slot max 0xCF (207 chars)
	cmp/hi	r0,r1
	bf	1f
	mov	r0,r1
1:	mov.w	@r5+,r0
	extu.w	r0,r0
	xor	r0,r4
	mul.l	r3,r4
	sts	macl,r4
	dt	r1
	bf	1b
2:	mov	r4,r0
	mov.l	@r15+,r5
	mov.l	@r15+,r4
	rts
	mov.l	@r15+,r3

! rw_bufof: r0 = buffer of row r4 (1-8). Clobbers r1.
rw_bufof:
	mov	r4,r0
	add	#-1,r0
	mov.w	rw_1180,r1
	mulu.w	r1,r0
	sts	macl,r0
	mov.l	rw_buf,r1
	rts
	add	r1,r0

rw_220:		.word 0x220
rw_114:		.word 0x114
rw_acc:		.word 0xACC
rw_1180:	.word 0x1180
rw_smw4:	.word 0x1180 / 16
rw_reqo:	.word T_REQ
rw_sigo:	.word T_SIG
rw_cf:		.word 0xCF
rw_1ca:		.word 0x2A + 0x1A0
	.p2align 2
rw_mode:	.long 0x0B54336C	! UI screen mode: 2/3 browse, 4 INFO/preview
rw_fnvb:	.long 0x811C9DC5	! FNV-1a 32-bit offset basis
rw_fnvp:	.long 0x01000193	! FNV-1a 32-bit prime
rw_slot1:	.long 0x0B5434EC + 0x220
rw_ent1:	.long 0x0B543438 + 20
rw_side:	.long 0x0B5434EC
rw_db:		.long 0x09437CD0	! -> the DB task's context
rw_tagc:	.long 0x17F94		! V3rc3: the TAG LIST's row cache (count, then rows)
rw_cache:	.long 0x124E0		! its cache of the visible list rows (side 0;
					! side 1 at +0xACC)
rw_tab:		.long RAMB+0x10000	! magic, rows, count; want[9] +0x10, done[9] +0x34
rw_buf:		.long RAMB+0x0	! eight 0x1180 small buffers
rw_big:		.long RAMB+0x9000	! one shared black big (0x6660)
rw_magic:	.long 0x52575633	! "RWV3"
rw_kill:	.long RAMB+0x1F7F0
rw_nomo:	.long 0x4F4D4F4E	! "NOMO": mods off
rw_meta:	.long RAMB+0x10100	! the rows' right-hand texts (main_touchaudio.s)

	.p2align 1
! rw_trkid: T = 1 iff r0 (extu.b of DBctx row+4) is one of stock FUN_084C958C's
! 18 rekordbox track icon codes (FUN_0828041A + FUN_0828056E). Preserves r1..r14.
rw_trkid:
	cmp/eq	#0x04,r0
	bt	1f
	cmp/eq	#0x2f,r0
	bt	1f
	cmp/eq	#0x5a,r0
	bt	1f
	cmp/eq	#0x5b,r0
	bt	1f
	cmp/eq	#0x60,r0
	bt	1f
	cmp/eq	#0x0c,r0
	bt	1f
	cmp/eq	#0x31,r0
	bt	1f
	cmp/eq	#0x5c,r0
	bt	1f
	cmp/eq	#0x5d,r0
	bt	1f
	cmp/eq	#0x61,r0
	bt	1f
	cmp/eq	#0x65,r0
	bt	1f
	cmp/eq	#0x66,r0
	bt	1f
	cmp/eq	#0x68,r0
	bt	1f
	cmp/eq	#0x69,r0
	bt	1f
	cmp/eq	#0x6b,r0
	bt	1f
	cmp/eq	#0x6c,r0
	bt	1f
	cmp/eq	#0x6e,r0
	bt	1f
	cmp/eq	#0x6f,r0
1:	rts
	nop
