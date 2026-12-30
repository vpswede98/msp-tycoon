extends "res://tests/case.gd"
## Which graphics level a new player starts on. The names are the ones the drivers report.

const INTEGRATED := RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
const DISCRETE := RenderingDevice.DEVICE_TYPE_DISCRETE_GPU

const CARDS: Dictionary[String, Array] = {
	"Low": [
		"NVIDIA GeForce GT 710", "NVIDIA GeForce GT 730", "NVIDIA GeForce GT 1030", "NVIDIA GeForce GTX 745", "NVIDIA GeForce GTX 750 Ti",
		"NVIDIA GeForce GTX 660", "NVIDIA GeForce GTX 760", "NVIDIA GeForce GTX 950", "NVIDIA GeForce GTX 960", "NVIDIA GeForce 840M", "NVIDIA GeForce 940MX",
		"NVIDIA GeForce GTX 860M", "NVIDIA GeForce GTX 960M", "NVIDIA GeForce MX150", "NVIDIA GeForce MX450", "NVIDIA GeForce GTX 1050", "NVIDIA GeForce GTX 1050 Ti",
		"NVIDIA GeForce GTX 1050 Ti with Max-Q Design", "Quadro K620", "Quadro P620", "Quadro M1000M", "NVIDIA T500", "NVIDIA T1000",
		"AMD Radeon HD 7850", "AMD Radeon R7 240", "AMD Radeon R7 370", "AMD Radeon R9 270X", "AMD Radeon R9 380", "Radeon RX 550", "Radeon RX 560 Series", "AMD Radeon RX 460",
		"Radeon 530", "AMD Radeon R5 M330",
	],
	"Medium": [
		"NVIDIA GeForce GTX 780", "NVIDIA GeForce GTX 970", "NVIDIA GeForce GTX 980", "NVIDIA GeForce GTX 980M", "NVIDIA GeForce GTX 1060 3GB", "NVIDIA GeForce GTX 1060 6GB",
		"NVIDIA GeForce GTX 1060 with Max-Q Design", "NVIDIA GeForce GTX 1650", "NVIDIA GeForce GTX 1650 SUPER", "NVIDIA GeForce GTX 1630", "NVIDIA GeForce GTX 1660 Ti with Max-Q Design",
		"NVIDIA GeForce RTX 2050", "NVIDIA GeForce RTX 3050", "NVIDIA GeForce RTX 3050 6GB Laptop GPU", "NVIDIA GeForce RTX 3050 Ti Laptop GPU", "NVIDIA RTX A1000", "Quadro P2000",
		"Radeon RX 470", "Radeon RX 480 Graphics", "Radeon RX 570 Series", "Radeon RX 580 Series", "Radeon RX 590 Series", "AMD Radeon RX 5500 XT", "AMD Radeon RX 6400", "AMD Radeon RX 6500 XT",
		"AMD Radeon R9 290X", "AMD Radeon R9 390 Series", "AMD Radeon R9 Fury Series", "Intel(R) Arc(TM) A380 Graphics", "Intel(R) Arc(TM) A370M Graphics",
	],
	"High": [
		"NVIDIA GeForce GTX 980 Ti", "NVIDIA GeForce GTX 1070", "NVIDIA GeForce GTX 1080 Ti", "NVIDIA GeForce GTX 1660", "NVIDIA GeForce GTX 1660 SUPER", "NVIDIA GeForce RTX 2060",
		"NVIDIA GeForce RTX 2070 with Max-Q Design", "NVIDIA GeForce RTX 2080 Ti", "NVIDIA GeForce RTX 3060", "NVIDIA GeForce RTX 3060 Laptop GPU", "NVIDIA GeForce RTX 3070 Ti", "NVIDIA GeForce RTX 3090",
		"NVIDIA GeForce RTX 4050 Laptop GPU", "NVIDIA GeForce RTX 4060", "NVIDIA GeForce RTX 4060 Ti", "NVIDIA GeForce RTX 4070 Ti", "NVIDIA GeForce RTX 4090", "NVIDIA GeForce RTX 5050",
		"NVIDIA GeForce RTX 5070", "NVIDIA GeForce RTX 5090", "NVIDIA TITAN Xp", "NVIDIA RTX A2000 12GB", "NVIDIA RTX A4000", "NVIDIA RTX 4000 Ada Generation", "Quadro RTX 4000",
		"Radeon RX Vega 56", "Radeon RX Vega 64", "AMD Radeon VII", "AMD Radeon RX 5600 XT", "AMD Radeon RX 5700 XT", "AMD Radeon RX 6600", "AMD Radeon RX 6700 XT", "AMD Radeon RX 6600M", "AMD Radeon RX 6950 XT",
		"AMD Radeon RX 7600", "AMD Radeon RX 7700S", "AMD Radeon RX 7800 XT", "AMD Radeon RX 7900 XTX", "AMD Radeon RX 7900 GRE", "AMD Radeon RX 9060 XT", "AMD Radeon RX 9070 XT", "AMD Radeon RX 9070 GRE",
		"Intel(R) Arc(TM) A580 Graphics", "Intel(R) Arc(TM) A750 Graphics", "Intel(R) Arc(TM) A770 Graphics", "Intel(R) Arc(TM) B570 Graphics", "Intel(R) Arc(TM) B580 Graphics",
	],
}
## Beside the processor, with the computer's own memory.
const BUILT_IN: Array[String] = [
	"Intel(R) HD Graphics 4600", "Intel(R) HD Graphics 520", "Intel(R) HD Graphics 630", "Intel(R) UHD Graphics 620", "Intel(R) UHD Graphics", "Intel(R) UHD Graphics 770", "Intel(R) Iris(R) Xe Graphics",
	"Intel(R) Iris(TM) Plus Graphics 655", "Intel(R) Arc(TM) Graphics", "Intel(R) Arc(TM) 140V GPU (16GB)", "Intel(R) Graphics", "AMD Radeon(TM) Graphics", "AMD Radeon(TM) R7 Graphics",
	"AMD Radeon(TM) Vega 8 Graphics", "AMD Radeon(TM) RX Vega 11 Graphics", "AMD Radeon(TM) 610M", "AMD Radeon(TM) 780M", "AMD Radeon 780M Graphics", "AMD Radeon(TM) 890M Graphics",
	"Qualcomm(R) Adreno(TM) X1-85 GPU", "Snapdragon(R) X Elite - X1E78100 - Qualcomm(R) Adreno(TM) GPU",
]


func test_cards_by_name() -> void:
	for level: String in CARDS:
		for card: String in CARDS[level]:
			equal(FirstLevel.for_card(card, DISCRETE, "12_1"), level, card)


func test_the_type_is_not_needed_for_a_card_that_is_known() -> void:
	for level: String in CARDS:
		for card: String in CARDS[level]:
			equal(FirstLevel.for_card(card), level, card)


func test_built_in_graphics_start_on_low() -> void:
	for card: String in BUILT_IN:
		equal(FirstLevel.for_card(card, INTEGRATED, "12_1"), "Low", card)
		equal(FirstLevel.for_card(card), "Low", card + ", without its type")


func test_the_big_one_in_a_processor_is_not_treated_as_a_small_one() -> void:
	equal(FirstLevel.for_card("AMD Radeon(TM) 8060S Graphics", INTEGRATED), "Medium", "8060S")


func test_a_card_nobody_has_heard_of_gets_medium() -> void:
	for card: String in ["Moore Threads MTT S80", "Glenfly Arise1020", "Something New 9000", "", "NVIDIA Graphics Device", "AMD Something"]:
		equal(FirstLevel.for_card(card, DISCRETE, "12_1"), "Medium", card)
	equal(FirstLevel.for_card("Something New", INTEGRATED, "12_1"), "Low", "unknown, and shares the computer's memory")
	equal(FirstLevel.for_card("Something Old", DISCRETE, "11_0"), "Low", "unknown and old")


func test_cards_that_do_not_exist_yet() -> void:
	for card: String in ["NVIDIA GeForce RTX 6060", "NVIDIA GeForce RTX 6090", "AMD Radeon RX 9950 XT", "Intel(R) Arc(TM) B770 Graphics"]:
		equal(FirstLevel.for_card(card, DISCRETE, "12_2"), "High", card)


func test_no_card_at_all() -> void:
	equal(FirstLevel.for_card("llvmpipe (LLVM 17.0.6, 256 bits)", RenderingDevice.DEVICE_TYPE_CPU), "Low", "llvmpipe")
	equal(FirstLevel.for_card("Microsoft Basic Render Driver"), "Low", "the driver Windows has when there is no other")
	equal(FirstLevel.for_card("VMware SVGA 3D", RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU), "Low", "a virtual machine")


func test_measuring_only_ever_goes_down_one_level() -> void:
	equal(FirstLevel.after_measuring("High", 9.0), "High", "fast enough")
	equal(FirstLevel.after_measuring("High", 31.0), "Medium", "too slow on High")
	equal(FirstLevel.after_measuring("Medium", 31.0), "Low", "too slow on Medium")
	equal(FirstLevel.after_measuring("Low", 90.0), "Low", "there is nothing under Low")
