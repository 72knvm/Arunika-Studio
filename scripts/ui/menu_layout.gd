extends RefCounted

const MENU_START_Y := 382.0
const MENU_ROW_HEIGHT := 65.0
const BUTTON_COUNT := 7


static func build(interface: CanvasLayer) -> Dictionary:
	var menu_controls := interface.get_node("Controls") as Control
	var title := menu_controls.get_node("Title") as Label
	var subtitle := menu_controls.get_node("Subtitle") as Label
	var menu_buttons: Array[Button] = []
	for i in range(BUTTON_COUNT):
		menu_buttons.append(menu_controls.get_node("MenuButton%d" % i) as Button)
	menu_buttons[1].grab_focus()
	var guide := menu_controls.get_node("ControlGuide") as Label
	var controller := interface.get_tree().root.get_node_or_null("ControllerInput")
	if is_instance_valid(controller):
		controller.bind_label(guide, "↑↓: Pilih  ·  Enter: Buka  ·  Esc: Kembali", "Stick / D-Pad: Pilih  ·  A: Buka  ·  B: Kembali", "Ketuk menu untuk memilih")
	return {"controls": menu_controls, "title": title, "subtitle": subtitle, "buttons": menu_buttons}


static func set_save_available(buttons: Array[Button], available: bool) -> void:
	buttons[0].visible = available
	buttons[0].disabled = not available
	buttons[0].focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	buttons[2].disabled = not available
	buttons[2].focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	var row := 0
	for button in buttons:
		if button.visible:
			button.position.y = MENU_START_Y + row * MENU_ROW_HEIGHT
			row += 1
