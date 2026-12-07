import 'package:flutter/material.dart';
import '../../constants.dart';
import '../../brand.dart';

class IntroTitleAndSubtitle extends StatelessWidget {
  const IntroTitleAndSubtitle({Key? key}):super(key:key);
  @override Widget build(BuildContext context)=>Column(children:const [
    OliveWordmark(width:174,white:true),
    SizedBox(height:defaultPadding),
    Text('Your next opportunity.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w800,height:1.1)),
    SizedBox(height:10),
    Text('Government and private careers, simplified.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white70,fontSize:14)),
    SizedBox(height:defaultPadding),
  ]);
}
