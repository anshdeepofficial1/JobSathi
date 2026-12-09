import 'package:flutter/material.dart';
import '../constants.dart';
import '../brand.dart';
import '../sathi.dart';
import '../setup.dart';
import './widgets/display_pictures.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key,this.fetchOnStart=true});
  final bool fetchOnStart;
  @override State<OnboardingScreen> createState()=>_OnboardingScreenState();
}
class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController animation;
  @override void initState(){
    super.initState();
    animation=AnimationController(vsync:this,duration:const Duration(milliseconds:420))..forward();
    if(widget.fetchOnStart)WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)store.refresh();});
  }
  @override void dispose(){animation.dispose();super.dispose();}
  void start()=>Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>const CareerSetup()));
  @override Widget build(BuildContext context){
    final scheme=Theme.of(context).colorScheme;
    return Scaffold(body:SafeArea(child:LayoutBuilder(builder:(context,box)=>SingleChildScrollView(
      padding:const EdgeInsets.fromLTRB(20,12,20,22),
      child:Center(child:ConstrainedBox(constraints:BoxConstraints(maxWidth:460,minHeight:box.maxHeight>34?box.maxHeight-34:0),child:Column(
        mainAxisAlignment:MainAxisAlignment.spaceBetween,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Row(children:[
            const OliveWordmark(width:108),
            const Spacer(),
            Container(decoration:BoxDecoration(border:Border.all(color:Theme.of(context).dividerColor),shape:BoxShape.circle),
              child:IconButton(tooltip:'Appearance',icon:const Icon(Icons.settings_brightness_outlined,size:21),onPressed:()=>go(context,const AppearancePage()))),
          ]),
          const SizedBox(height:18),
          AnimatedBuilder(animation:store,builder:(context,_)=>DisplayPictures(size:MediaQuery.sizeOf(context),dpAnimation:CurvedAnimation(parent:animation,curve:Curves.easeOut),listings:store.latestFetchedJobs,loading:store.loading,onRefresh:store.refresh)),
          const SizedBox(height:23),
          Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('BUILD YOUR FUTURE',style:TextStyle(fontSize:11,fontWeight:FontWeight.w700,letterSpacing:1.5,color:isDark(context)?primaryColor:const Color(0xFF556600))),
            const SizedBox(height:8),
            Text('Your next\nopportunity.',style:TextStyle(color:scheme.onSurface,fontSize:box.maxWidth<350?34:40,fontWeight:FontWeight.w800,height:1.06,letterSpacing:-1.7)),
            const SizedBox(height:10),
            Text('Find government and private jobs that fit you. Build your profile, manage your resume and apply through official portals.',style:TextStyle(color:scheme.onSurface.withOpacity(.72),fontSize:14,height:1.55)),
          ]),
          const SizedBox(height:22),
          ElevatedButton(onPressed:start,style:ElevatedButton.styleFrom(backgroundColor:primaryColor,foregroundColor:Colors.black,elevation:0,minimumSize:const Size(double.infinity,58),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20))),child:const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[SizedBox(width:24),Flexible(child:Text('Get started',textAlign:TextAlign.center,style:TextStyle(fontSize:16,fontWeight:FontWeight.bold))),Icon(Icons.arrow_forward)])),
          const SizedBox(height:10),
          Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.lock_outline,size:14,color:scheme.onSurface.withOpacity(.55)),const SizedBox(width:6),Flexible(child:Text('Your profile stays on your device.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:scheme.onSurface.withOpacity(.65))))]),
        ],
      ))),
    ))));
  }
}
