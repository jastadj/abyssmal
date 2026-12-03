class_name UIWidgetScript
extends RefCounted

## Base class for UI widget scripts.
## A widget script must start with:   extends UIWidgetScript
## Override any of the callbacks below. The API will grow over time.
##
## Useful calls on `widget` (a UIWidget):
##   widget.widget_name                      name from the layout
##   widget.set_image(index, archive, source) change the image (archive/source optional)
##   widget.get_image_index() / get_archive()
##   widget.move_to(Vector2i) / get_pos() / get_size() / get_rect()
##   widget.visible = false                  hide/show

## The widget this script controls. Set before _on_ready is called.
var widget:UIWidget = null

# ---- callbacks ----

## Called once when the screen starts.
func _on_ready() -> void:
	pass

## Called every frame.
func _on_update(_delta:float) -> void:
	pass

## Mouse button pressed on this widget. pos is relative to the widget's top left.
func _on_click(_button:int, _pos:Vector2i) -> void:
	pass

## Mouse button released after a click that started on this widget.
func _on_release(_button:int, _pos:Vector2i) -> void:
	pass

func _on_mouse_enter() -> void:
	pass

func _on_mouse_exit() -> void:
	pass

# ---- helpers ----

## Find another widget on the same screen by name.
func get_widget(widget_name:String) -> UIWidget:
	if widget and widget.screen:
		return widget.screen.get_widget(widget_name)
	return null
