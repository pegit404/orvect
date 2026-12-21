extends Node3D

var elapsed := 0.0
var awake := false
var charge := 0.0
var lamps: Array[StandardMaterial3D] = []

func _ready():
    var noise := FastNoiseLite.new()
    noise.frequency = 0.12
    var grain := NoiseTexture2D.new()
    grain.noise = noise
    grain.seamless = true
    for obj in find_children("*","MeshInstance3D",true,false):
        if obj == $Cavern:
            continue
        for i in obj.mesh.get_surface_count():
            var source = obj.mesh.surface_get_material(i)
            if not source is StandardMaterial3D:
                continue
            var m: StandardMaterial3D = source.duplicate()
            obj.set_surface_override_material(i,m)
            if m.emission_enabled:
                if $StarterShip.is_ancestor_of(obj):
                    m.albedo_color = Color(0.022,0.033,0.042)
                    m.metallic = 0.0
                    m.roughness = 0.8
                    m.emission = Color(0.055,0.73,1.0) if m.emission.b > m.emission.r else (Color(1,0.27,0.035) if m.emission.r > m.emission.b else Color(0.63,0.91,1))
                    lamps.append(m)
            else:
                m.albedo_texture = grain
                m.uv1_triplanar = true
                m.uv1_scale = Vector3.ONE * 0.37
                m.albedo_color = m.albedo_color.lightened(0.13)
    print("Ship lighting surfaces: ",lamps.size())

func _process(delta: float):
    elapsed += delta
    charge = move_toward(charge,1.0 if awake else 0.0,delta*0.52)
    var pulse := 0.5+0.5*sin(elapsed*2.2)
    $Core.light_energy = 0.01 + pulse*0.02 + 2.5*charge
    for i in lamps.size():
        lamps[i].emission_energy_multiplier = 0.002 + pulse*0.005 + 1.35*smoothstep(i*0.15,0.55+i*0.15,charge)

func _unhandled_key_input(event: InputEvent):
    if event.is_action_pressed("ui_accept"):
        awake = not awake
