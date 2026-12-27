// Werte je Figur. Beide Shader brauchen dieselbe Reihenfolge, sonst vertauscht Godot sie.
instance uniform vec3 farbe : instance_index(0) = vec3(1.0, 0.5, 0.2);
instance uniform vec3 licht_a : instance_index(1) = vec3(0.12);
instance uniform vec3 licht_b : instance_index(2) = vec3(0.05);
instance uniform vec3 licht_c : instance_index(3) = vec3(0.02);
instance uniform float miene : instance_index(4) = 0.0;   // 0 wach, 1 froh, 2 denkt, 3 fragt, 4 schläft, 5 spricht
instance uniform vec2 blick : instance_index(5) = vec2(0.0);
instance uniform float zeit : instance_index(6) = 0.0;    // eigener Takt, damit nicht alle gleichzeitig blinzeln
instance uniform float glimmen : instance_index(7) = 1.0;
