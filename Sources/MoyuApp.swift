import SwiftUI
@main struct MoyuApp: App {
 var body: some Scene { WindowGroup { Reader() } }
}
struct Reader: View {
 let lines = [("她抬起头，看着窗外的雨。",""),("你怎么这么晚才回来？","Why did you come back so late?"),("我只是有点累，想一个人待一会儿。","I'm just a little tired. I want to be alone for a while.")]
 var body: some View { NavigationView { ScrollView { VStack(alignment:.leading,spacing:20) { ForEach(lines.indices,id:\.self) { i in VStack(alignment:.leading,spacing:6) { Text(lines[i].0).font(.title2); if !lines[i].1.isEmpty { Text(lines[i].1).foregroundColor(.secondary) } }.frame(maxWidth:.infinity,alignment:.leading) } }.padding() }.navigationTitle("墨语") } }
}