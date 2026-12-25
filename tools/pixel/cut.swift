// 일러스트에서 인물·괴물만 남기고 배경을 지운다. 맥의 Vision 을 쓰므로 이 컴퓨터 안에서만 돈다 (macOS 14 이상).
//   swift tools/pixel/cut.swift <결과 폴더> <원본 png>...
import CoreImage
import Foundation
import Vision

let ctx = CIContext()
let out = CommandLine.arguments[1]
var failed = false
for p in CommandLine.arguments.dropFirst(2) {
	let u = URL(fileURLWithPath: p)
	do {
		let h = VNImageRequestHandler(url: u)
		let r = VNGenerateForegroundInstanceMaskRequest()
		try h.perform([r])
		guard let o = r.results?.first else { print("대상을 못 찾음:", p); failed = true; continue }
		let b = try o.generateMaskedImage(ofInstances: o.allInstances, from: h, croppedToInstancesExtent: false)
		try ctx.writePNGRepresentation(of: CIImage(cvPixelBuffer: b), to: URL(fileURLWithPath: out + "/" + u.lastPathComponent), format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
	} catch { print("실패:", p, error); failed = true }
}
exit(failed ? 1 : 0)
