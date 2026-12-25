import CoreGraphics
import Foundation
@main struct Tests {
 static func main() throws {
    let a = Screen(id:"a",area:CGRect(x:-900,y:20,width:900,height:600))
    let b = Screen(id:"b",area:CGRect(x:0,y:20,width:900,height:600))
    func w(_ title:String,_ doc:String? = nil)->Window {
        Window(app:"test", title:title,screen:"a",document:doc,frame:CGRect(x:300,y:-10,width:800,height:900))
    }
    assert(setupKey([a,b]) == setupKey([b,a]))
    assert(w("a").target([a]) == CGRect(x:-800,y:20,width:800,height:600))
    assert(w("a").target([b]) == nil)
    let saved = [w("A"),w("B")]
    assert(match(saved,[w("B"),w("A")]).map{$0.1} == [1,0])
    assert(match(saved,[w("C"),w("D")]).isEmpty)
    assert(match([w("A")],[w("B")]).isEmpty)
    assert(match(saved,[w("B"),w("C")]).map{$0.0.title} == ["B"])
    assert(match([w("A"),w("A")],[w("A")]).isEmpty)
    assert(match([w("A")],[w("A"),w("A")]).isEmpty)
    assert(match([w("")],[w("")]).isEmpty)
    assert(match([w("A","path1")],[w("A","path2")]).isEmpty)
    assert(match([w("A","path1")],[w("B","path1")]).count == 1)
    let span = Window(app:"x",title:"A",screen:"a",frame:CGRect(x:500,y:20,width:800,height:500))
    assert(span.target([a,b]) == CGRect(x:-400,y:40,width:800,height:500))
    let right = Window(app:"x",title:"A",screen:"b",frame:CGRect(x:-400,y:20,width:800,height:500))
    assert(right.target([a,b]) == span.target([a,b]))
    let legacy = Data(#"[{"name":"old","setup":"a","windows":[{"app":"test","title":"A","screen":"a","pid":1,"token":1,"frame":[[0,0],[200,100]]}]}]"#.utf8)
    let old = try JSONDecoder().decode([Layout].self,from:legacy)
    assert(match(old[0].windows,[w("A")]).count == 1)
    print("15 layout checks passed")
 }
}
