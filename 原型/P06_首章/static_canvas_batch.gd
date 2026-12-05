extends RefCounted

# Ordered static 2D geometry, rebuilt only when the owning CanvasItem redraws.
# Retain draw order for translucent geometry and flush before native commands.
# Stroke coverage is adapted from Godot ed1daf0bf (MIT), whose notice follows.
# https://github.com/godotengine/godot/blob/ed1daf0bf/servers/rendering/renderer_canvas_cull.cpp
# Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
# Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.
const FEATHER := 1.25

var target: CanvasItem
var points := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var commands := 0
var triangles := 0


func _init(canvas: CanvasItem) -> void:
	target = canvas


func flush() -> void:
	if indices.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(target.get_canvas_item(), indices, points, colors)
	commands += 1
	triangles += indices.size() / 3
	points = PackedVector2Array()
	colors = PackedColorArray()
	indices = PackedInt32Array()


func _append(vertices: PackedVector2Array, tints: PackedColorArray, faces: PackedInt32Array) -> void:
	var base := points.size()
	points.append_array(vertices)
	colors.append_array(tints)
	for index in faces:
		indices.append(base + index)


func _strip(vertices: PackedVector2Array, tints: PackedColorArray) -> void:
	var base := points.size()
	var face_index := indices.size()
	points.append_array(vertices)
	colors.append_array(tints)
	indices.resize(face_index + (vertices.size() - 2) * 3)
	for index in range(2, vertices.size()):
		indices[face_index] = base + index - 2
		indices[face_index + 1] = base + index - 1
		indices[face_index + 2] = base + index
		face_index += 3


func draw_colored_polygon(polygon: PackedVector2Array, color: Color) -> void:
	var faces := Geometry2D.triangulate_polygon(polygon)
	if faces.is_empty():
		return
	var tints := PackedColorArray()
	tints.resize(polygon.size())
	tints.fill(color)
	_append(polygon, tints, faces)


func draw_line(from: Vector2, to: Vector2, color: Color, width := -1.0, antialiased := false) -> void:
	if width <= 0.0:
		flush()
		target.draw_line(from, to, color, width, antialiased)
		return
	draw_polyline(PackedVector2Array([from, to]), color, width, antialiased)


func draw_polyline(path: PackedVector2Array, color: Color, width := -1.0, antialiased := false) -> void:
	if path.size() < 2:
		return
	if width <= 0.0:
		flush()
		target.draw_polyline(path, color, width, antialiased)
		return
	# Native AA compensates the solid core before adding coverage fringes.
	if antialiased:
		if width <= FEATHER * 2.0 + 0.00001:
			width *= 0.5
		elif width <= FEATHER * 4.0 + 0.00001:
			width = lerpf(width * 0.5, width - FEATHER * 0.5, (width - FEATHER * 2.0) / (FEATHER * 2.0))
		else:
			width -= FEATHER * 0.5
	var feather := FEATHER * minf(width, 1.0) if antialiased else 0.0
	var clear := Color(color, 0.0)
	var loop := path[0].is_equal_approx(path[-1])
	var directions: Array[Vector2] = []
	for index in range(path.size() - 1):
		directions.append((path[index + 1] - path[index]).normalized())
	var first := Vector2.ZERO
	var last := Vector2.ZERO
	for direction in directions:
		if not direction.is_zero_approx():
			if first.is_zero_approx():
				first = direction
			last = direction
	if first.is_zero_approx():
		return
	var core := PackedVector2Array()
	var core_colors := PackedColorArray()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var edge_colors := PackedColorArray()
	var previous := Vector2.ZERO
	for index in path.size():
		var direction: Vector2 = directions[index] if index < directions.size() else previous
		if direction.is_zero_approx():
			direction = previous
		if loop and index == 0:
			previous = last
		elif loop and index == path.size() - 1:
			previous = first
		var normal := first.orthogonal() if index == 0 and not loop else last.orthogonal() if index == path.size() - 1 and not loop else direction.orthogonal()
		if (loop or index > 0) and (loop or index < path.size() - 1):
			var bisector := (previous * direction.length() - direction * previous.length()).normalized()
			var sine := sin(bisector.angle_to(previous))
			if not is_zero_approx(sine) and not direction.is_equal_approx(previous):
				normal = bisector * clampf(1.0 / sine, -3.0, 3.0)
		var edge := normal * width * 0.5
		var border := normal * feather
		var at := path[index]
		if antialiased and not loop and index == 0:
			var cap := -direction * feather
			core.append(at + edge + cap)
			core.append(at - edge + cap)
			core_colors.append(clear)
			core_colors.append(clear)
			left.append(at + edge + cap)
			left.append(at + edge + cap + border)
			right.append(at - edge + cap)
			right.append(at - edge + cap - border)
			edge_colors.append(clear)
			edge_colors.append(clear)
		core.append(at + edge)
		core.append(at - edge)
		core_colors.append(color)
		core_colors.append(color)
		if antialiased:
			left.append(at + edge)
			left.append(at + edge + border)
			right.append(at - edge)
			right.append(at - edge - border)
			edge_colors.append(color)
			edge_colors.append(clear)
		if antialiased and not loop and index == path.size() - 1:
			var cap := last * feather
			core.append(at + edge + cap)
			core.append(at - edge + cap)
			core_colors.append(clear)
			core_colors.append(clear)
			left.append(at + edge)
			left.append(at + edge + cap + border)
			left.append(at + edge + cap)
			right.append(at - edge)
			right.append(at - edge + cap - border)
			right.append(at - edge + cap)
			edge_colors.append(color)
			edge_colors.append(clear)
			edge_colors.append(clear)
		previous = direction
	_strip(core, core_colors)
	if antialiased:
		_strip(left, edge_colors)
		_strip(right, edge_colors)


func draw_circle(position: Vector2, radius: float, color: Color, filled := true, width := -1.0, antialiased := false) -> void:
	if not filled:
		flush()
		target.draw_circle(position, radius, color, filled, width, antialiased)
		return
	# Match the native filled-circle 64-segment fan and optional coverage ring.
	const SEGMENTS := 64
	var solid_radius := maxf(0.0, radius - FEATHER * 0.25) if antialiased else radius
	var ring := PackedVector2Array()
	var ring_colors := PackedColorArray()
	var vertices := PackedVector2Array()
	var tints := PackedColorArray()
	var faces := PackedInt32Array()
	var clear := Color(color, 0.0)
	var feather := FEATHER * solid_radius if solid_radius * 2.0 < 1.0 else FEATHER
	vertices.resize(SEGMENTS + 2)
	vertices[0] = position
	tints.resize(vertices.size())
	tints.fill(color)
	faces.resize(SEGMENTS * 3)
	if antialiased:
		ring.resize((SEGMENTS + 1) * 2)
		ring_colors.resize(ring.size())
	for index in SEGMENTS + 1:
		var angle := float(index) * TAU / float(SEGMENTS)
		var direction := Vector2(cos(angle), sin(angle))
		var inner := position + direction * solid_radius
		vertices[index + 1] = inner
		if index < SEGMENTS:
			var face_index := index * 3
			faces[face_index] = 0
			faces[face_index + 1] = index + 1
			faces[face_index + 2] = index + 2
		if antialiased:
			var ring_index := index * 2
			ring[ring_index] = inner
			ring[ring_index + 1] = position + direction * (solid_radius + feather)
			ring_colors[ring_index] = color
			ring_colors[ring_index + 1] = clear
	_append(vertices, tints, faces)
	if antialiased:
		_strip(ring, ring_colors)


func draw_rect(rect: Rect2, color: Color, filled := true, width := -1.0) -> void:
	if filled:
		draw_colored_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]), color)
	else:
		flush()
		target.draw_rect(rect, color, false, width)


func draw_string(font: Font, position: Vector2, text: String, alignment := HORIZONTAL_ALIGNMENT_LEFT,
		width := -1.0, font_size := 16, modulate := Color.WHITE) -> void:
	flush()
	target.draw_string(font, position, text, alignment, width, font_size, modulate)
