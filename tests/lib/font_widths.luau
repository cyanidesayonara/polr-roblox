--!strict
-- How wide each character is, in thousandths of an em, by weight: Montserrat
-- (OFL), which Roblox draws its Gotham fonts with or very near it. Lets the
-- headless layout (tests/lib/fake_gui.luau) tell whether words fit.
local Widths = {}

-- A Roblox TextSize is the line's height; the em is this much of it.
Widths.EM_SHARE = 1 / 1.219

local CHARS =
	" !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~àáèéíïòóúüçñÀÁÈÉÍÏÒÓÚÜÇÑ·’–×¡¿"

local BY_WEIGHT: { [number]: string } = {
	[500] = "269 268 391 703 621 843 686 210 337 338 400 582 227 383 227 352 667 370 574 572 669 574 617 598 644 617 227 227 582 582 582 573 1034 732 757 713 826 670 635 772 812 310 513 719 594 955 812 840 722 840 727 621 587 791 712 1126 673 647 657 333 352 333 583 500 600 598 682 571 682 612 353 690 681 279 284 615 279 1057 681 635 682 682 410 501 414 677 559 899 552 559 521 351 299 351 582 598 598 612 612 279 279 635 635 677 677 571 681 732 732 670 670 310 310 840 840 791 791 713 812 267 227 500 582 268 573",
	[700] = "283 289 437 720 638 877 728 230 357 358 434 599 262 386 262 392 679 392 590 592 689 595 637 620 660 637 262 262 599 599 599 589 1035 766 765 724 826 671 639 771 808 328 541 740 604 955 808 844 732 844 735 638 618 788 746 1163 714 676 671 368 392 368 600 500 600 617 690 591 692 631 387 700 691 301 307 655 301 1049 691 655 690 690 431 531 435 687 598 937 595 598 543 391 309 391 599 617 617 631 631 301 301 655 655 687 687 591 691 766 766 671 671 328 328 844 844 788 788 724 808 302 262 500 599 289 589",
	[900] = "300 314 489 740 657 917 777 254 381 381 473 620 304 390 304 440 692 418 608 614 712 619 661 645 678 661 304 304 620 620 620 606 1037 806 773 737 826 673 644 769 804 350 574 765 617 954 804 848 743 848 745 657 654 784 786 1206 762 710 687 410 440 410 620 500 600 639 700 615 705 653 426 711 702 326 334 701 326 1040 702 678 700 700 456 565 460 698 644 977 645 644 570 438 320 438 620 639 639 653 653 326 326 678 678 698 698 615 702 806 806 673 673 350 350 848 848 784 784 737 804 344 304 500 620 314 606",
}

local tables: { [number]: { [string]: number } } = {}
for weight, list in BY_WEIGHT do
	local t: { [string]: number } = {}
	local values = string.split(list, " ")
	local i = 0
	for _, code in utf8.codes(CHARS) do
		i += 1
		t[utf8.char(code)] = assert(tonumber(values[i])) / 1000
	end
	tables[weight] = t
end

local WIDEST = 0.9 -- em, for a character the table lacks

-- text's width in pixels on one line at a Roblox TextSize.
function Widths.measure(text: string, size: number, weight: number): number
	local t = tables[weight] or tables[500]
	local w = 0
	for _, code in utf8.codes(text) do
		w += t[utf8.char(code)] or WIDEST
	end
	return w * size * Widths.EM_SHARE
end

return Widths
