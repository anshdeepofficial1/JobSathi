import 'package:flutter/material.dart';
import '../constants.dart';
import '../brand.dart';
import '../sathi.dart';
import '../setup.dart';
import './widgets/display_pictures.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({Key? key}):super(key:key);
  @override State<OnboardingScreen> createState()=>_OnboardingScreenState();
}
class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController animation;
  @override void initState(){super.initState();animation=AnimationController(vsync:this,duration:const Duration(milliseconds:650))..forward();}
  @override void dispose(){animation.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    body:SafeArea(child:LayoutBuilder(builder:(context,box)=>SingleChildScrollView(
      padding:const EdgeInsets.all(20),
      child:ConstrainedBox(constraints:BoxConstraints(minHeight:box.maxHeight>40?box.maxHeight-40:0),child:Column(mainAxisAlignment:MainAxisAlignment.spaceBetween,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const OliveWordmark(width:108),IconButton(tooltip:'Appearance',icon:const Icon(Icons.settings_brightness_outlined),onPressed:()=>go(context,const AppearancePage()))]),
        const SizedBox(height:16),
        SizedBox(height:300,child:DisplayPictures(size:MediaQuery.of(context).size,dpAnimation:CurvedAnimation(parent:animation,curve:Curves.easeOut))),
        const SizedBox(height:24),
        const Text('Your next opportunity.',style:TextStyle(fontSize:34,fontWeight:FontWeight.w800,height:1.1)),
        const SizedBox(height:12),
        const Text('Discover government and private jobs, build your profile and take the next step in your career.',style:TextStyle(fontSize:16,height:1.5)),
        const SizedBox(height:24),
        ElevatedButton(onPressed:()=>Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>const CareerSetup())),style:ElevatedButton.styleFrom(backgroundColor:primaryColor,foregroundColor:Colors.black,minimumSize:const Size(double.infinity,58),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(30))),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:const [SizedBox(width:24),Text('Get started',style:TextStyle(fontSize:16,fontWeight:FontWeight.bold)),Icon(Icons.arrow_forward)])),
        const SizedBox(height:12),
        const Text('Company logos illustrate career possibilities; check current listings for vacancies.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.grey)),
      ])),
    ))),
  );
}
