extends Node3D
# Hangar (Node3D), no required children.
var camera: Camera3D = Camera3D.new()
var title: Label = Label.new()
var ship: Node3D
var spin: bool = true

func _ready() -> void:
    ship = preload("res://models/Vesper_Lift.glb").instantiate() as Node3D
    add_child(ship)
    ship.rotation.y = 2.55
    title.text = "ORVECT     /     VESPER LIFT"
    add_child(camera)
    camera.position = Vector3(0,15,24)
    camera.look_at(Vector3.ZERO)
    camera.fov = 48
    var env := Environment.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.45,0.55,0.8)
    env.ambient_light_energy = 0.65
    camera.environment = env
    for i in 2:
        var sun := DirectionalLight3D.new()
        add_child(sun)
        sun.rotation_degrees = Vector3(-48,35,0) if i==0 else Vector3(-16,-135,0)
        sun.light_color = Color.WHITE if i==0 else Color(0.4,0.75,1)
        sun.light_energy = 1.5
    add_child(title)
    title.position = Vector2(38,32)
    title.add_theme_font_size_override("font_size",26)
    title.modulate = Color("7cf5df")
    var help := Label.new()
    add_child(help)
    help.position = Vector2(38,652)
    help.text = "DRAG   ORBIT      /      WHEEL   ZOOM      /      SPACE   AUTO ROTATE      /      R   RESET"

    if "--verify" in OS.get_cmdline_user_args():
        assert(ship.find_children("*","MeshInstance3D",true,false).size()>0)
        get_tree().quit()

func _process(delta: float) -> void:
    if spin:
        ship.rotate_y(delta*0.32)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed:
        if event.keycode==KEY_SPACE:
            spin = not spin
        elif event.keycode==KEY_R:
            camera.fov = 48
            ship.rotation = Vector3(0,2.55,0)
    if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        spin = false
        ship.global_rotate(Vector3.UP,event.relative.x*0.009)
        ship.global_rotate(Vector3.RIGHT,event.relative.y*0.009)
    if event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP:
            camera.fov = maxf(16,camera.fov-3)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            camera.fov = minf(80,camera.fov+3)
