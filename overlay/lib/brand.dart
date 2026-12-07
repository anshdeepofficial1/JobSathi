import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'constants.dart';

const appName = 'Olive – Government Careers';
const brandTagline = 'Government Careers, Simplified.';
const brandAssets = 'lib/homeScreen/assets/icons/';
const _channel = MethodChannel('jobsathi/native');
final appearance = ValueNotifier<ThemeMode>(ThemeMode.system);
ThemeMode parseAppearance(String? value) {
  if(value == 'light') return ThemeMode.light;
  if(value == 'dark') return ThemeMode.dark;
  return ThemeMode.system;
}
String appearanceName(ThemeMode mode) => mode == ThemeMode.light ? 'light' : mode == ThemeMode.dark ? 'dark' : 'system';
Future<void> restoreAppearance() async {
  try {appearance.value = parseAppearance(await _channel.invokeMethod<String>('themeGet'));} catch (_) {}
}
Future<void> setAppearance(ThemeMode mode) async {
  appearance.value = mode;
  await _channel.invokeMethod('themeSet', appearanceName(mode));
}
bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
Color oliveSurface(BuildContext context) => Theme.of(context).colorScheme.surface;
Color oliveMutedSurface(BuildContext context) => isDark(context) ? const Color(0xFF303030) : const Color(0xFFF0F0F0);

class OliveWordmark extends StatelessWidget {
  final double width;
  final bool? white;
  const OliveWordmark({Key? key,this.width=108,this.white}):super(key:key);
  @override Widget build(BuildContext context) => Image.asset(
    brandAssets + ((white ?? isDark(context)) ? 'olive_wordmark_white.png':'olive_wordmark_black.png'),
    width:width, fit:BoxFit.contain, semanticLabel:'Olive',
  );
}
class OliveBrandBanner extends StatelessWidget {
  const OliveBrandBanner({Key? key}):super(key:key);
  @override Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color:primaryColor,borderRadius:BorderRadius.circular(20)),
    clipBehavior:Clip.antiAlias,
    child:Row(children:[
      SizedBox(width:92,height:130,child:Image.asset(brandAssets+'olive_banner_mark.png',fit:BoxFit.cover,excludeFromSemantics:true)),
      Expanded(child:Padding(padding:const EdgeInsets.fromLTRB(12,12,12,12),child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:const [
        OliveWordmark(white:false,width:100),
        SizedBox(height:9),
        Text('Your next opportunity.',style:TextStyle(color:Colors.black,fontSize:15,fontWeight:FontWeight.bold)),
        SizedBox(height:4),
        Text('Government & private careers.',style:TextStyle(color:Colors.black,fontSize:12)),
      ]))),
    ]),
  );
}
class AppearancePage extends StatelessWidget {
  const AppearancePage({Key? key}):super(key:key);
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Appearance')),
    body:ValueListenableBuilder<ThemeMode>(valueListenable:appearance,builder:(context,mode,_)=>ListView(
      padding:const EdgeInsets.all(20),children:[
        const Text('Choose your theme',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
        const SizedBox(height:8),
        const Text('System follows your device’s light or dark setting automatically.'),
        const SizedBox(height:20),
        for(final option in ThemeMode.values)
          Card(shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20)),child:RadioListTile<ThemeMode>(
            value:option,groupValue:mode,
            secondary:Icon(option==ThemeMode.light?Icons.light_mode_outlined:option==ThemeMode.dark?Icons.dark_mode_outlined:Icons.settings_brightness_outlined),
            title:Text(option==ThemeMode.light?'Light':option==ThemeMode.dark?'Dark':'System (Auto)'),
            subtitle:Text(option==ThemeMode.light?'Bright, clean appearance':option==ThemeMode.dark?'Low-light appearance':'Match your device'),
            onChanged:(value)async{if(value==null)return;try{await setAppearance(value);}catch(_){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Theme changed, but could not save preference.')));}},
          )),
      ],
    )),
  );
}
