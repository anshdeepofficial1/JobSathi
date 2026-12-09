import 'package:flutter/material.dart';
import '../../constants.dart';
import '../../job_data.dart';
import '../../sathi.dart';

/// An employer preview is either backed by a fetched listing, or explicitly
/// labelled as a recruitment source. Never present a brand as an open vacancy.
class WelcomeEmployer {
  final String name, domain, sector, url;
  final int? count;
  const WelcomeEmployer(this.name,this.domain,this.sector,this.url,{this.count});
  bool get government=>sector=='Government';
}

List<WelcomeEmployer> welcomeEmployers(Iterable<Vacancy> listings) {
  final groups=<String,List<Vacancy>>{};
  for(final job in listings.where((j)=>j.isJob&&j.employer.trim().isNotEmpty&&j.employer!='Recruiting department')){
    groups.putIfAbsent('${job.sector}|${job.employer.toLowerCase()}',()=>[]).add(job);
  }
  final employers=groups.values.map((jobs)=>WelcomeEmployer(jobs.first.employer,jobs.first.domain,jobs.first.sector,jobs.first.url,count:jobs.length)).toList();
  final government=employers.where((e)=>e.government).toList();
  final private=employers.where((e)=>!e.government).toList();
  return [for(var i=0;i<6;i++)...[if(i<government.length)government[i],if(i<private.length)private[i]]].take(6).toList();
}

/// Official destinations from the app's existing source registry, not sample jobs.
List<WelcomeEmployer> welcomeSources()=>[
  WelcomeEmployer('SSC',employerDomains['SSC']!,'Government',portals['SSC']!),
  WelcomeEmployer('UPSC',employerDomains['UPSC']!,'Government',portals['UPSC']!),
  WelcomeEmployer('IBPS',employerDomains['IBPS']!,'Government',portals['IBPS']!),
  WelcomeEmployer('CRED',employerDomains['CRED']!,'Private','https://careers.cred.club/openings'),
  WelcomeEmployer('100ms',employerDomains['100ms']!,'Private','https://jobs.lever.co/100ms'),
  WelcomeEmployer('JumpCloud',employerDomains['JumpCloud']!,'Private','https://jumpcloud.com/careers/job-listings'),
];

class DisplayPictures extends StatelessWidget {
  const DisplayPictures({super.key,required this.size,required this.dpAnimation,this.listings=const [],this.loading=false,this.onRefresh});
  final Size size;
  final Animation<double> dpAnimation;
  final List<Vacancy> listings;
  final bool loading;
  final VoidCallback? onRefresh;
  @override Widget build(BuildContext context){
    final live=welcomeEmployers(listings);
    final hasLive=live.isNotEmpty;
    final items=hasLive?live:welcomeSources();
    return Container(
      padding:const EdgeInsets.all(16),
      decoration:BoxDecoration(
        gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFFD9FF69),primaryColor,Color(0xFFB7EF24)]),
        borderRadius:BorderRadius.circular(32),
        border:Border.all(color:const Color(0xFFBADF53)),
      ),
      child:LayoutBuilder(builder:(context,box){
        final cols=box.maxWidth<250?2:3;
        final tileWidth=(box.maxWidth-(cols-1)*8)/cols;
        return Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
          Row(children:[
            Flexible(child:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:6),decoration:BoxDecoration(color:Colors.black,borderRadius:BorderRadius.circular(30)),child:Row(mainAxisSize:MainAxisSize.min,children:[
              Icon(hasLive?Icons.circle:Icons.public,size:10,color:primaryColor),const SizedBox(width:6),
              Flexible(child:Text(hasLive?'LATEST LISTINGS':'SOURCE DIRECTORY',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:9,color:Colors.white,fontWeight:FontWeight.w700,letterSpacing:.65))),
            ]))),
            const Spacer(),
            if(onRefresh!=null)IconButton(tooltip:'Refresh job sources',onPressed:loading?null:onRefresh,icon:const Icon(Icons.refresh,color:Colors.black),visualDensity:VisualDensity.compact),
          ]),
          const SizedBox(height:8),
          Text(hasLive?'Explore employers':'Explore career sources',style:const TextStyle(color:Colors.black,fontWeight:FontWeight.w800,fontSize:23,letterSpacing:-.8,height:1.1)),
          const SizedBox(height:5),
          Text(hasLive?'Employers in the latest fetched listings.':'Official recruitment websites. Open to check opportunities.',style:const TextStyle(color:Color(0xFF32420D),fontSize:11,height:1.4)),
          const SizedBox(height:14),
          FadeTransition(opacity:dpAnimation,child:Wrap(spacing:8,runSpacing:8,children:[
            for(final item in items) SizedBox(width:tileWidth,child:_EmployerTile(item:item)),
          ])),
          const SizedBox(height:12),
          if(loading)const LinearProgressIndicator(minHeight:2,backgroundColor:Color(0xFFB1D94D),color:Colors.black),
          const SizedBox(height:7),
          Row(children:[
            Icon(hasLive?Icons.check_circle_outline:Icons.info_outline,size:14,color:Colors.black87),
            const SizedBox(width:6),
            Expanded(child:Text(loading?'Checking job sources…':hasLive?'Listings are not a guarantee of an open application.':'No live listings loaded yet. Browse official sources instead.',style:const TextStyle(fontSize:10,color:Colors.black87,height:1.35))),
          ]),
        ]);
      }),
    );
  }
}

class _EmployerTile extends StatelessWidget{
  final WelcomeEmployer item;
  const _EmployerTile({required this.item});
  @override Widget build(BuildContext context)=>Material(
    color:const Color(0xFFF7FBEA),
    borderRadius:BorderRadius.circular(17),
    child:InkWell(
      borderRadius:BorderRadius.circular(17),
      onTap:()=>item.count==null?openLink(context,item.url):go(context,JobListPage(initialQuery:item.name,initialSector:item.sector)),
      child:Padding(padding:const EdgeInsets.symmetric(horizontal:5,vertical:9),child:Column(mainAxisSize:MainAxisSize.min,children:[
        EmployerLogo(employer:item.name,domain:item.domain,government:item.government,size:42),
        const SizedBox(height:5),
        ConstrainedBox(constraints:const BoxConstraints(minHeight:26),child:Center(child:Text(item.name,textAlign:TextAlign.center,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.black,fontSize:11,fontWeight:FontWeight.w700,height:1.15)))),
        const SizedBox(height:4),
        Row(mainAxisAlignment:MainAxisAlignment.center,children:[
          Icon(item.government?Icons.account_balance_outlined:Icons.business_center_outlined,size:11,color:const Color(0xFF4D5A3A)),
          const SizedBox(width:3),
          Flexible(child:Text(item.count==null?(item.government?'Govt.':'Private'):'${item.count} listed',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Color(0xFF4D5A3A),fontSize:9,fontWeight:FontWeight.w600))),
        ]),
      ])),
    ),
  );
}
