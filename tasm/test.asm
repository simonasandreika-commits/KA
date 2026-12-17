.model tiny
.code
org 100h
start:
	or	al, 5
	or	ax, 1234h
	or	bl, cl
	or	bx, cx
	or	[bx+si], al
	or	ax, [bp+di+12h]
	or	cl, [bp-2]
	or	word ptr ds:[1234h], 5
	or	byte ptr es:[bx-100h], 0F0h
	or	word ptr [si+1000h], 1234h
	or	word ptr [di], -1
	mul	bl
	mul	word ptr [di]
	imul	cx
	imul	byte ptr cs:[bx+si+7]
	shl	al, 1
	shl	word ptr [bx], 1
	shl	dx, cl
	shl	byte ptr [bp+3], cl

	clc
	stc
	cmc
	cld
	std
	cli
	mov	ax, 4C00h		; neatpazinta
	int	21h			; neatpazinta
	mov	ax, 0C3F8h		; C3 ir F8 operande - neturi buti atpazinti
	lock or [bx], al
	rep movsb
	ret
	ret	4
	retf
	retf	8
	call	far ptr start
.186
	shl	ax, 3
	imul	ax, bx, 10
	imul	dx, [si], 1234h
	rept	150			; kad failas butu didesnis uz buferi
	or	al, 1
	clc
	endm
	db	0F7h, 06h, 34h		; nepilna komanda failo gale
end start
