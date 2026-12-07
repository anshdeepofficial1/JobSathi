import 'package:flutter/material.dart';
import '../../constants.dart';
import '../../job_data.dart';

class DisplayPictures extends StatelessWidget {
  const DisplayPictures({Key? key,required this.size,required this.dpAnimation}):super(key:key);
  final Size size;
  final Animation<double> dpAnimation;
  @override Widget build(BuildContext context)=>Container(
    decoration:BoxDecoration(color:primaryColor,borderRadius:BorderRadius.circular(32)),
    padding:const EdgeInsets.all(16),
    child:LayoutBuilder(builder:(context,box){
      final logoSize=(box.maxWidth/5).clamp(32.0,68.0).toDouble();
      return Center(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
        const Text('A world of opportunities',textAlign:TextAlign.center,style:TextStyle(color:Colors.black,fontWeight:FontWeight.w700,fontSize:20)),
        const SizedBox(height:14),
        FadeTransition(opacity:dpAnimation,child:Wrap(alignment:WrapAlignment.center,spacing:12,runSpacing:12,children:[
          for(final name in ['Google','Microsoft','Apple','Spotify','PhonePe','SSC','Indian Railways','ISRO','CRED'])
            EmployerLogo(employer:name,domain:employerDomains[name]??'',size:logoSize)
        ])),
        const SizedBox(height:12),
        const Text('Government  •  Private sector',style:TextStyle(color:Colors.black,fontWeight:FontWeight.w600,fontSize:12)),
      ]));
    }),
  );
}
