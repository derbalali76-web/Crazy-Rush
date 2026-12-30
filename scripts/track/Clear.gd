class_name Clear
extends RefCounted
## زينة وُجد أنها تدخل مجال الركض (تراها ولا تعيقك): الأشجار والصخور تُحذف، والجروف تُنزل تحت سطح الطريق.
## تُولَّد بـ tools/make_clear.py من فحص كل مجسمات الحلبة (DevShot --mode=intrude). Vector3(x، مقدار الإنزال أو 0 للحذف، z)

const CUT := {
	4: {"bush_a": [Vector3(94.18, 0.00, -431.32), Vector3(102.55, 0.00, -274.52)], "bush_b": [Vector3(169.20, 0.00, -434.71)], "bush_c": [Vector3(-0.92, 0.00, -88.73), Vector3(85.30, 0.00, -437.81)], "fern_a": [Vector3(90.65, 0.00, -433.63), Vector3(165.81, 0.00, -432.87), Vector3(211.65, 0.00, -412.28), Vector3(446.07, 0.00, -397.31)], "fern_b": [Vector3(-9.43, 0.00, -49.07), Vector3(23.89, 0.00, -508.73), Vector3(84.70, 0.00, -128.32), Vector3(102.09, 0.00, -376.24), Vector3(102.59, 0.00, -420.27), Vector3(114.51, 0.00, -287.26), Vector3(203.54, 0.00, -418.23), Vector3(253.84, 0.00, -408.32), Vector3(288.11, 0.00, -458.11), Vector3(495.14, 0.00, -298.59)], "grass_c": [Vector3(170.24, 0.00, -432.54)], "log": [Vector3(180.90, 0.00, -435.22)], "pine_b": [Vector3(139.28, 0.00, -305.72)], "rock_b": [Vector3(-1.47, 0.00, -91.17)], "rock_c": [Vector3(175.57, 0.00, -434.45), Vector3(177.68, 0.00, -434.95), Vector3(179.40, 0.00, -434.54), Vector3(181.48, 0.00, -434.68)], "rock_d": [Vector3(-9.90, 0.00, -62.71), Vector3(110.15, 0.00, -424.82), Vector3(114.27, 0.00, -422.18), Vector3(165.31, 0.00, -429.50), Vector3(167.81, 0.00, -430.88), Vector3(171.99, 0.00, -432.46), Vector3(175.90, 0.00, -433.29), Vector3(179.88, 0.00, -433.15), Vector3(184.95, 0.00, -429.11)], "shroom_a": [Vector3(6.82, 0.00, -46.71)], "tree_a": [Vector3(42.44, 0.00, -318.43), Vector3(50.18, 0.00, -329.23), Vector3(50.30, 0.00, -282.96), Vector3(52.24, 0.00, -332.94), Vector3(119.31, 0.00, -285.28), Vector3(228.62, 0.00, -385.47), Vector3(360.67, 0.00, -392.01)], "tree_b": [Vector3(-4.32, 0.00, -467.19), Vector3(-4.26, 0.00, -480.91), Vector3(-1.54, 0.00, -456.12), Vector3(31.58, 0.00, -359.44), Vector3(48.69, 0.00, -223.17), Vector3(50.78, 0.00, -284.03), Vector3(51.99, 0.00, -282.96), Vector3(59.23, 0.00, -338.00), Vector3(76.46, 0.00, -484.09), Vector3(114.88, 0.00, -353.49)], "tree_c": [Vector3(21.65, 0.00, -207.52), Vector3(37.96, 0.00, -513.96), Vector3(330.36, 0.00, -416.45)], "tree_d": [Vector3(-0.77, 0.00, -424.66), Vector3(1.46, 0.00, -494.43), Vector3(1.92, 0.00, -418.77), Vector3(45.74, 0.00, -333.58), Vector3(51.42, 0.00, -330.91), Vector3(52.38, 0.00, -272.09), Vector3(56.17, 0.00, -270.57), Vector3(64.06, 0.00, -266.31), Vector3(95.64, 0.00, -358.34), Vector3(108.36, 0.00, -275.09)]},
	6: {"v_arch": [Vector3(-49.12, 0.00, -3.95)], "v_cliff_a": [Vector3(37.60, 1.93, -77.25), Vector3(44.78, 1.91, -67.63), Vector3(53.29, 1.92, -59.25), Vector3(64.29, 1.94, -54.50), Vector3(74.95, 1.92, -49.17)], "v_vein": [Vector3(-46.60, 0.00, 5.98), Vector3(-45.75, 0.00, 4.97), Vector3(-44.97, 0.00, 3.96)]},
	8: {"d_pyramid": [Vector3(-60.00, 0.00, -250.00)]},
	9: {"f_root": [Vector3(334.25, 0.00, -315.48)], "lamp": [Vector3(32.02, 0.00, -357.26), Vector3(66.86, 0.00, -322.04), Vector3(129.95, 0.00, -447.12), Vector3(139.33, 0.00, -560.41), Vector3(161.87, 0.00, -575.32), Vector3(187.49, 0.00, -566.69)]},
}


static func cut(n: String, o: Vector3) -> bool:
	for c in CUT.get(TrackData.layout, {}).get(n, []):
		if absf(c.x - o.x) < 0.2 and absf(c.z - o.z) < 0.2:
			return true
	return false


static func keep(n: String, xfs: Array) -> Array:
	var list: Array = CUT.get(TrackData.layout, {}).get(n.trim_suffix("_lo"), [])
	if list.is_empty():
		return xfs
	var out := []
	for xf in xfs:
		var o: Vector3 = xf.origin
		var hit := false
		for c in list:
			if absf(c.x - o.x) < 0.2 and absf(c.z - o.z) < 0.2:
				hit = true
				if c.y > 0.0:
					out.append(Transform3D(xf.basis, o - Vector3(0, c.y, 0)))
				break
		if not hit:
			out.append(xf)
	return out
