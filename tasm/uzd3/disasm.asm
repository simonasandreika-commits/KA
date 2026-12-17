; 3 uzduotis: disassembleris (8 variantas)
; Atpazista: visus Jcc (JO..JG) ir JCXZ, NEG, RCL, ADC, ESC,
;            AAM, AAD, CBW, CWD, HLT, WAIT, LOCK
; Naudojimas: disasm ivestis.com [rezultatas.asm]
;   - jei nera parametru, baitai ivedami sesioliktaineje sistemoje
;   - jei nera antro parametro, rezultatas rodomas ekrane
; Atliko: Simonas Andreika

.model small
jumps				; leidzia toliu salygines sokimus
.stack 100h

BUFDYDIS equ 512		; skaitymo buferio dydis

.data
	pagalba  db "Naudojimas: disasm ivestis.com [rezultatas.asm]", 13,10
	         db "Be parametru baitai ivedami sesioliktaineje sistemoje.", 13,10, "$"
	klaida1  db "Nepavyko atidaryti ivesties failo", 13,10, "$"
	klaida2  db "Nepavyko sukurti rezultatu failo", 13,10, "$"
	prasau   db "Iveskite baitus (pvz. 74 05 98 F4): $"

	; mnemonikai (zodis baigiasi nuliu)
	s_adc    db "ADC  ",0
	s_neg    db "NEG  ",0
	s_rcl    db "RCL  ",0
	s_esc    db "ESC  ",0
	s_jcxz   db "JCXZ ",0
	s_db     db "DB   ",0
	s_byte   db "BYTE PTR ",0
	s_word   db "WORD PTR ",0
	s_cl     db "CL",0

	; komandos be operandu: opkodas + vardas, po 6 baitus
	vienos   db 98h,"CBW",0,0,  99h,"CWD",0,0,  9Bh,"WAIT",0
	         db 0F0h,"LOCK",0,  0F4h,"HLT",0,0
	         db 0D4h,"AAM",0,0, 0D5h,"AAD",0,0	; dvieju baitu (antras 0Ah)
	KIEKVIEN equ 7

	; salyginiai sokimai 70h..7Fh, po 6 baitus
	jtab     db "JO   ",0, "JNO  ",0, "JB   ",0, "JAE  ",0
	         db "JE   ",0, "JNE  ",0, "JBE  ",0, "JA   ",0
	         db "JS   ",0, "JNS  ",0, "JP   ",0, "JNP  ",0
	         db "JL   ",0, "JGE  ",0, "JLE  ",0, "JG   ",0

	; registrai: pirma 8 po 8 bitus, paskui 8 po 16 bitu
	regvard  db "ALCLDLBLAHCHDHBHAXCXDXBXSPBPSIDI"

	; adresavimo bazes (r/m 0..7), po 6 baitus
	bazes    db "BX+SI",0, "BX+DI",0, "BP+SI",0, "BP+DI",0
	         db "SI",0,0,0,0, "DI",0,0,0,0, "BP",0,0,0,0, "BX",0,0,0,0

	cmd      db 130 dup(0)		; komandine eilute
	invardas dw 0			; ivesties failo vardas (0 - nera)
	outvardas dw 0			; rezultatu failo vardas (0 - nera)
	inh      dw 0			; ivesties failo handle
	outh     dw 1			; rezultatu handle (1 - ekranas)
	ivest    db 250, 0, 250 dup(?)	; klaviaturos ivedimas
	buf      db BUFDYDIS dup(?)	; skaitymo buferis
	buflen   dw 0			; kiek baitu buferyje
	bufpos   dw 0			; kuris baitas dabar disasemblinamas
	failo_pab db 0			; 1 - failas baigesi
	adr      dw 100h		; dabartines komandos adresas (COM: 100h)
	starts   dw ?			; komandos pradzia buferyje
	ilgis    dw ?			; komandos ilgis baitais
	tekst    db 60 dup(?)		; komandos tekstas
	eil      db 100 dup(?)		; isvedama eilute

	dyd      db 0			; 0 - baitas, 1 - zodis
	ptrf     db 0			; 1 - rasyti BYTE PTR / WORD PTR
	opk      db 0			; opkodas
	modb     db 0			; baitas po opkodo (modrm)

.code

start:
	mov ah, 62h		; bx = PSP
	int 21h
	mov ax, @data
	mov es, ax
	mov ds, bx
	mov cl, ds:[80h]	; parametru ilgis
	mov ch, 0
	mov si, 81h		; parametrai nuo 81h
	mov di, offset cmd
	rep movsb		; nukopijuojam i cmd
	mov ds, ax

	mov si, offset cmd
	call vardas		; pirmas parametras
	mov invardas, dx
	call vardas		; antras parametras
	mov outvardas, dx

	cmp invardas, 0
	je klaviatura

	mov bx, invardas
	cmp word ptr [bx], '?/'	; "/?"
	je rodyti_pagalba

	mov ax, 3D00h		; atidarom ivesties faila
	mov dx, invardas
	int 21h
	jc ivest_klaida
	mov inh, ax

	cmp outvardas, 0	; ar yra rezultatu failas
	je cikl
	mov ah, 3Ch		; sukuriam rezultatu faila
	mov cx, 0
	mov dx, outvardas
	int 21h
	jc isvest_klaida
	mov outh, ax
	jmp cikl

klaviatura:			; baitai ivedami klaviatura
	mov ah, 9
	mov dx, offset prasau
	int 21h
	mov ah, 0Ah
	mov dx, offset ivest
	int 21h
	mov ah, 2		; Enter grazina tik CR, nuleidziam eilute
	mov dl, 10
	int 21h
	mov si, offset ivest + 2
	mov cl, ivest[1]	; kiek simboliu ivesta
	mov ch, 0
	mov di, offset buf
	mov bh, 0		; 0 - laukiam pirmo skaitmens
	jcxz ivestas
skaitom:
	lodsb
	call hexreiksme		; al -> skaitmuo, CF=1 jei ne hex
	jc kitas_simb
	cmp bh, 0
	jne antras_skait
	mov bl, al		; pirmas skaitmuo
	mov bh, 1
	jmp kitas_simb
antras_skait:
	shl bl, 1		; bl = bl * 16
	shl bl, 1
	shl bl, 1
	shl bl, 1
	or bl, al
	mov [di], bl
	inc di
	mov bh, 0
kitas_simb:
	loop skaitom
ivestas:
	mov ax, di
	sub ax, offset buf
	mov buflen, ax
	mov failo_pab, 1
	jmp cikl

; pagrindinis ciklas: viena komanda per apejima
cikl:
	call papildyti
	mov ax, buflen
	cmp bufpos, ax
	jae pabaiga_cikle

	mov si, offset buf
	add si, bufpos
	mov starts, si
	mov di, offset tekst
	call dekoduoti		; si pasislenka per visa komanda

	mov ax, si
	sub ax, starts		; ax = komandos ilgis
	mov bx, bufpos
	add bx, ax
	cmp bx, buflen		; jei komanda nukirsta failo gale
	jbe ilgis_geras
	mov ax, buflen
	sub ax, bufpos
ilgis_geras:
	mov ilgis, ax
	add bufpos, ax

	; formuojam eilute: adresas, baitai, tekstas
	mov di, offset eil
	mov ax, adr
	call hexw
	mov al, ':'
	stosb
	mov al, ' '
	stosb
	mov si, starts
	mov cx, ilgis
baitai:
	lodsb
	call hexb
	mov al, ' '
	stosb
	loop baitai
	mov cx, 6		; tarpai iki 6 baitu stulpelio galo
	sub cx, ilgis
	jcxz be_tarpu
	mov bx, cx
	shl cx, 1
	add cx, bx		; cx = 3 * (6 - ilgis)
tarpai:
	mov al, ' '
	stosb
	loop tarpai
be_tarpu:
	mov dx, offset tekst
	call rasyk
	mov al, 13
	stosb
	mov al, 10
	stosb

	mov cx, di		; irasom eilute
	sub cx, offset eil
	mov dx, offset eil
	mov bx, outh
	mov ah, 40h
	int 21h

	mov ax, ilgis
	add adr, ax
	jmp cikl

rodyti_pagalba:
	mov dx, offset pagalba
	jmp spausdinti
ivest_klaida:
	mov dx, offset klaida1
	jmp spausdinti
isvest_klaida:
	mov dx, offset klaida2
spausdinti:
	mov ah, 9
	int 21h
pabaiga_cikle:			; atidarytus failus uzdaro pats DOS
	mov ax, 4C00h
	int 21h

; ------------------------------------------------------------
; paima kita parametra is [si]. grazina dx = jo pradzia (0 - nebera)
vardas proc
vardas1:
	cmp byte ptr [si], ' '	; tarpus praleidziam
	jne vardas2
	inc si
	jmp vardas1
vardas2:
	mov dx, 0
	cmp byte ptr [si], 0	; parametru pabaiga
	je vardas_ret
	mov dx, si
vardas3:
	inc si
	cmp byte ptr [si], ' '
	je vardas4
	cmp byte ptr [si], 0
	jne vardas3
	jmp vardas_ret
vardas4:
	mov byte ptr [si], 0	; vardo gale 0
	inc si
vardas_ret:
	ret
vardas endp

; ------------------------------------------------------------
; jei buferyje liko maziau nei 6 baitai, perkelia juos i pradzia
; ir pridega is failo
papildyti proc
	cmp failo_pab, 1
	je pap_ret
	mov ax, buflen
	sub ax, bufpos		; ax = kiek liko
	cmp ax, 6
	jae pap_ret
	mov cx, ax
	mov si, offset buf
	add si, bufpos
	mov di, offset buf
	rep movsb		; likuti i pradzia
	mov bufpos, 0
	mov buflen, ax
	mov bx, inh
	mov cx, BUFDYDIS
	sub cx, ax
	mov dx, offset buf
	add dx, ax
	mov ah, 3Fh		; skaitom i likusia vieta
	int 21h
	jc pap_pab
	cmp ax, 0
	je pap_pab
	add buflen, ax
	jmp pap_ret
pap_pab:
	mov failo_pab, 1
pap_ret:
	ret
papildyti endp

; ------------------------------------------------------------
; dekoduoja viena komanda is [si], tekstas rasomas i [di]
; grazina si = kitos komandos pradzia
dekoduoti proc
	mov al, [si]
	mov opk, al
	mov ah, al
	and ah, 1
	mov dyd, ah		; jauniausias bitas - dydis
	mov ah, [si+1]
	mov modb, ah
	and ah, 38h		; ah = modrm reg laukas * 8
	mov ptrf, 1

	mov bl, al		; salyginiai sokimai 70h..7Fh
	sub bl, 70h
	cmp bl, 0Fh
	ja d_ne_jcc
	mov al, 6
	mul bl
	mov dx, offset jtab
	add dx, ax
	jmp d_rel
d_ne_jcc:
	mov dx, offset s_jcxz
	cmp al, 0E3h
	je d_rel

	mov bx, offset vienos	; ieskom lenteleje
	mov cx, KIEKVIEN
d_iesk:
	cmp al, [bx]
	je d_viena
	add bx, 6
	loop d_iesk

	mov bl, al
	and bl, 0FEh
	cmp bl, 14h		; 14h, 15h
	je d_adc_acc
	cmp bl, 0F6h		; F6h, F7h
	je d_neg
	mov bl, al
	and bl, 0FCh
	cmp bl, 10h		; 10h..13h
	je d_adc_rm
	cmp bl, 80h		; 80h..83h
	je d_adc_imm
	cmp bl, 0D0h		; D0h..D3h
	je d_rcl
	and bl, 0F8h
	cmp bl, 0D8h		; D8h..DFh
	je d_esc

d_nez:				; nezinomas baitas
	inc si
	mov dx, offset s_db
	call rasyk
	mov al, opk
	call hexb_h
	jmp d_pab

d_rel:				; Jcc, JCXZ: tikslas = adresas + 2 + poslinkis
	call rasyk
	mov al, [si+1]
	cbw
	add ax, adr
	add ax, 2
	call hexw_h
	add si, 2
	jmp d_pab

d_viena:
	mov dx, bx
	inc dx			; vardas po opkodo
	and al, 0FEh
	cmp al, 0D4h		; AAM, AAD
	jne d_vienas
	cmp modb, 0Ah
	jne d_nez
	inc si
d_vienas:
	inc si
	call rasyk
	jmp d_pab

d_adc_acc:			; ADC AL/AX, betarpiskas
	inc si
	mov dx, offset s_adc
	call rasyk
	mov al, 0
	call regas
	call kablelis
	call betarp
	jmp d_pab

d_adc_rm:			; ADC r/m <-> registras
	mov ptrf, 0
	inc si
	mov dx, offset s_adc
	call rasyk
	mov al, ah		; al = registro numeris
	mov cl, 3
	shr al, cl
	test opk, 2		; kryptis
	jz d_mr
	call regas		; ADC registras, r/m
	call kablelis
	call modrm_op
	jmp d_pab
d_mr:				; ADC r/m, registras
	push ax
	call modrm_op
	call kablelis
	pop ax
	call regas
	jmp d_pab

d_adc_imm:			; ADC r/m, betarpiskas (reg = 2)
	cmp ah, 10h
	jne d_nez
	mov dx, offset s_adc
	call op_rm
	call kablelis
	call betarp
	jmp d_pab

d_neg:				; reg = 3
	cmp ah, 18h
	jne d_nez
	mov dx, offset s_neg
	call op_rm
	jmp d_pab

d_rcl:				; reg = 2
	cmp ah, 10h
	jne d_nez
	mov dx, offset s_rcl
	call op_rm
	call kablelis
	mov dx, offset s_cl
	test opk, 2		; D2, D3: per CL
	jnz d_cl
	mov al, '1'		; D0, D1: per 1
	stosb
	jmp d_pab
d_cl:
	call rasyk
	jmp d_pab

d_esc:				; ESC numeris, r/m
	mov ptrf, 0
	mov dyd, 1
	inc si
	mov dx, offset s_esc
	call rasyk
	mov al, opk
	and al, 7
	mov cl, 3
	shl al, cl		; opkodo jaunesnieji 3 bitai
	shr ah, cl		; reg laukas
	or al, ah
	call hexb_h
	call kablelis
	call modrm_op

d_pab:
	mov byte ptr [di], 0	; teksto pabaiga
	ret
dekoduoti endp

; praleidzia opkoda, iraso mnemonika [dx] ir r/m operanda
op_rm proc
	inc si
	call rasyk
	call modrm_op
	ret
op_rm endp

; betarpiskas operandas pagal opkodo 2 jaun. bitus:
; 0, 2 - baitas; 1 - zodis; 3 - baitas, isplestas iki zodzio
betarp proc
	lodsb
	mov bl, opk
	and bl, 3
	cmp bl, 1
	je bet_zodis
	cmp bl, 3
	je bet_zenkl
	call hexb_h
	ret
bet_zodis:
	mov ah, [si]
	inc si
	jmp bet_w
bet_zenkl:
	cbw
bet_w:
	call hexw_h
	ret
betarp endp

; ------------------------------------------------------------
; [si] - modrm baitas. Iraso r/m operanda i [di], si pereina per
; modrm ir poslinki
modrm_op proc
	lodsb
	mov bl, al
	and bl, 7		; bl = r/m
	and al, 0C0h		; al = mod (00h, 40h, 80h, C0h)
	cmp al, 0C0h
	jne mo_atmintis
	mov al, bl		; mod = 11: r/m yra registras
	call regas
	ret
mo_atmintis:
	mov cl, al		; cl = mod
	cmp ptrf, 0
	je mo_be_ptr
	mov dx, offset s_byte
	cmp dyd, 0
	je mo_ptr
	mov dx, offset s_word
mo_ptr:
	call rasyk
mo_be_ptr:
	mov al, '['
	stosb
	cmp cl, 0
	jne mo_baze
	cmp bl, 6
	je mo_disp16		; mod=00, r/m=110: tiesioginis adresas
mo_baze:
	mov al, 6
	mul bl
	mov dx, offset bazes
	add dx, ax
	call rasyk
	cmp cl, 0
	je mo_galas
	mov al, '+'
	cmp cl, 80h
	je mo_zenklas16
	mov ah, [si]		; 8 bitu poslinkis su zenklu
	inc si
	cmp ah, 80h
	jb mo_disp8
	mov al, '-'
	neg ah
mo_disp8:
	stosb
	mov al, ah
	call hexb_h
	jmp mo_galas
mo_zenklas16:
	stosb
mo_disp16:
	lodsw
	call hexw_h
mo_galas:
	mov al, ']'
	stosb
	ret
modrm_op endp

; ------------------------------------------------------------
; al = registro numeris (0..7), dyd = dydis. Iraso pavadinima i [di]
regas proc
	push bx
	mov bl, dyd
	shl bl, 1		; dyd * 8
	shl bl, 1
	shl bl, 1
	add bl, al
	mov bh, 0
	shl bx, 1		; po 2 raides
	mov ax, word ptr regvard[bx]
	stosw
	pop bx
	ret
regas endp

; iraso ", "
kablelis proc
	mov al, ','
	stosb
	mov al, ' '
	stosb
	ret
kablelis endp

; nukopijuoja zodi su nuliu pabaigoje is [dx] i [di]
rasyk proc
	push si
	mov si, dx
rasyk1:
	lodsb
	cmp al, 0
	je rasyk2
	stosb
	jmp rasyk1
rasyk2:
	pop si
	ret
rasyk endp

; al -> du sesioliktainiai simboliai i [di]
hexb proc
	push ax
	push cx
	mov ah, al
	mov cl, 4
	shr al, cl
	call skaitmuo
	mov al, ah
	call skaitmuo
	pop cx
	pop ax
	ret
hexb endp

; ax -> keturi sesioliktainiai simboliai i [di]
hexw proc
	push ax
	mov al, ah
	call hexb
	pop ax
	call hexb
	ret
hexw endp

; tas pats, tik gale prideda 'h'
hexb_h proc
	call hexb
	mov al, 'h'
	stosb
	ret
hexb_h endp

hexw_h proc
	call hexw
	mov al, 'h'
	stosb
	ret
hexw_h endp

; al apatiniai 4 bitai -> simbolis 0..9, A..F i [di]
skaitmuo proc
	and al, 0Fh
	add al, '0'
	cmp al, '9'
	jbe skaitmuo_ok
	add al, 7
skaitmuo_ok:
	stosb
	ret
skaitmuo endp

; al = ASCII simbolis -> al = reiksme 0..15, CF=1 jei ne sesioliktainis
hexreiksme proc
	cmp al, '0'
	jb nera_hex
	cmp al, '9'
	jbe yra_skaicius
	and al, 0DFh		; mazoji -> didzioji
	cmp al, 'A'
	jb nera_hex
	cmp al, 'F'
	ja nera_hex
	sub al, 'A' - 10
	clc
	ret
yra_skaicius:
	sub al, '0'
	clc
	ret
nera_hex:
	stc
	ret
hexreiksme endp

end start
