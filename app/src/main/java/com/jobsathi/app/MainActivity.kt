package com.jobsathi.app

import android.os.Bundle
import android.content.Intent
import android.net.Uri
import android.graphics.Paint
import android.graphics.pdf.PdfDocument
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.*
import org.json.JSONArray

class MainActivity:ComponentActivity(){
 private lateinit var store:Store
 override fun onCreate(savedInstanceState:Bundle?){
  super.onCreate(savedInstanceState); enableEdgeToEdge(); store=Store(this); Alerts.schedule(this)
  setContent {
   val dark=isSystemInDarkTheme()
   MaterialTheme(colorScheme=if(dark) darkColorScheme(primary=Color(0xFF8DD8D4),secondary=Color(0xFFB4CCC9)) else lightColorScheme(primary=Color(0xFF075E60),secondary=Color(0xFF526B64),surface=Color(0xFFF7FAF8),primaryContainer=Color(0xFFC5EEE9))){
    App()
   }
  }
 }
 private fun open(url:String){if(url.startsWith("https://"))runCatching{startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(url))) }.onFailure{android.widget.Toast.makeText(this,"No browser available",android.widget.Toast.LENGTH_SHORT).show()}}
 @Composable fun App(){
  var onboard by remember{mutableStateOf(store.get("welcome")!="done")}
  var step by remember{mutableIntStateOf(0)}
  var tab by remember{mutableIntStateOf(0)}
  var screen by remember{mutableStateOf("")}
  var jobs by remember{mutableStateOf(store.jobs())}
  var loading by remember{mutableStateOf(false)}
  var message by remember{mutableStateOf("")}
  var search by remember{mutableStateOf("")}
  var source by remember{mutableStateOf("All")}
  var sort by remember{mutableStateOf(false)}
  var selected by remember{mutableStateOf<Job?>(null)}
  var saved by remember{mutableStateOf(store.get("saved").split("\n").filter{it.isNotBlank()}.toSet())}
  var applied by remember{mutableStateOf(store.get("applied").split("\n").filter{it.isNotBlank()}.toSet())}
  val scope=rememberCoroutineScope()
  val permission=rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()){}
  fun refresh(){if(loading)return;scope.launch{loading=true;message="";val found=withContext(Dispatchers.IO){fetchJobs()};if(found.isNotEmpty()){jobs=found;store.cache(found)}else message="Sources are unavailable right now. Try again or visit the official sites.";loading=false}}
  LaunchedEffect(onboard){if(!onboard)refresh()}
  if(onboard){
   val headings=listOf("Your next chapter starts here","Find the right opportunity","Prepare with confidence")
   val descriptions=listOf("Government careers, organized around you. Explore recruitment notices in one place.","Build your candidate profile, save opportunities and visit official application portals.","Keep your resumes, exam resources and recruitment alerts together.")
   val icons=listOf(Icons.Default.Work,Icons.Default.Person,Icons.Default.School)
   Column(Modifier.fillMaxSize().safeDrawingPadding().padding(28.dp),verticalArrangement=Arrangement.SpaceBetween){
    Text("JOBSATHI  •  CAREER COMPANION",style=MaterialTheme.typography.labelLarge,color=MaterialTheme.colorScheme.primary)
    Column(verticalArrangement=Arrangement.spacedBy(24.dp)){
     Surface(Modifier.fillMaxWidth().height(220.dp),shape=RoundedCornerShape(40.dp),color=MaterialTheme.colorScheme.primaryContainer){Box(contentAlignment=Alignment.Center){Icon(icons[step],null,Modifier.size(100.dp),tint=MaterialTheme.colorScheme.onPrimaryContainer)}}
     Text(headings[step],style=MaterialTheme.typography.displaySmall,fontWeight=FontWeight.Bold)
     Text(descriptions[step],style=MaterialTheme.typography.bodyLarge)
    }
    Column(verticalArrangement=Arrangement.spacedBy(12.dp)){Text("${step+1} OF 3",color=MaterialTheme.colorScheme.primary);Button(onClick={if(step<2)step++ else {store.set("welcome","done");onboard=false;if(android.os.Build.VERSION.SDK_INT>=33)permission.launch("android.permission.POST_NOTIFICATIONS")}},modifier=Modifier.fillMaxWidth().height(56.dp)){Text(if(step<2)"Continue" else "Get started")};TextButton(onClick={store.set("welcome","done");onboard=false},modifier=Modifier.fillMaxWidth()){Text("Skip introduction")}}
   };return
  }
  val tabs=listOf("Home","Jobs","Prepare","Applied","Profile")
  val icons=listOf(Icons.Default.Home,Icons.Default.Search,Icons.Default.School,Icons.Default.Assignment,Icons.Default.Person)
  Scaffold(topBar={Surface(tonalElevation=1.dp){Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal=20.dp,vertical=12.dp),verticalAlignment=Alignment.CenterVertically){
   if(screen.isNotEmpty()||selected!=null)IconButton(onClick={selected=null;screen=""}){Icon(Icons.Default.ArrowBack,"Back")}
   Column(Modifier.weight(1f)){Text("JobSathi",fontWeight=FontWeight.ExtraBold,fontSize=25.sp);Text("Discover · Qualify · Apply",style=MaterialTheme.typography.labelMedium)}
   IconButton(onClick={selected=null;screen="Alerts"}){Icon(Icons.Default.Notifications,"Alerts")}
  }}},bottomBar={NavigationBar{tabs.forEachIndexed{i,t->NavigationBarItem(selected=tab==i,onClick={tab=i;screen="";selected=null},icon={Icon(icons[i],t)},label={Text(t)})}}}){padding->
   LazyColumn(Modifier.fillMaxSize().padding(padding),contentPadding=PaddingValues(20.dp),verticalArrangement=Arrangement.spacedBy(14.dp)){
    val job=selected
    if(job!=null){
     item{Heading("Recruitment notice","Source: ${job.source}");Text(job.title,style=MaterialTheme.typography.headlineMedium,fontWeight=FontWeight.Bold)}
     item{Panel{Text("Check the official notice",fontWeight=FontWeight.Bold);Text("Age, qualifications, salary, vacancies, deadline and category rules must be confirmed in the official advertisement. This listing is not a verified eligibility decision.");Button(onClick={open(job.url)},modifier=Modifier.fillMaxWidth()){Text("Open source notice")};OutlinedButton(onClick={open(sources[job.source]?:sources.getValue("FreeJobAlert"))},modifier=Modifier.fillMaxWidth()){Text("Visit source website")}}}
     item{Button(onClick={saved=if(job.url in saved)saved-job.url else saved+job.url;store.set("saved",saved.joinToString("\n"))},modifier=Modifier.fillMaxWidth()){Text(if(job.url in saved)"Remove bookmark" else "Save opportunity")};OutlinedButton(onClick={applied=if(job.url in applied)applied-job.url else applied+job.url;store.set("applied",applied.joinToString("\n"))},modifier=Modifier.fillMaxWidth()){Text(if(job.url in applied)"Remove application record" else "Mark as applied (manually)")}}
    }else if(screen=="Alerts"){
     item{Heading("Notifications","Stay informed");var enabled by remember{mutableStateOf(store.get("alerts","yes")=="yes")};Panel{Row(verticalAlignment=Alignment.CenterVertically){Text("New recruitment notices",Modifier.weight(1f));Switch(enabled,onCheckedChange={enabled=it;store.set("alerts",if(it)"yes" else "no")})};Text("Background checks approximately every six hours, subject to Android restrictions.");Button(onClick={if(android.os.Build.VERSION.SDK_INT>=33)permission.launch("android.permission.POST_NOTIFICATIONS")}){Text("Enable system notifications")}}}
    }else if(screen=="Resumes"){item{ResumeEditor()}}
    else if(tab==0){
     item{Heading("Hello, "+store.get("Name","future achiever").ifBlank{"future achiever"},"Your career, one step at a time")}
     item{Surface(shape=RoundedCornerShape(28.dp),color=MaterialTheme.colorScheme.primaryContainer){Column(Modifier.padding(24.dp),verticalArrangement=Arrangement.spacedBy(12.dp)){Text("Find your next opportunity",style=MaterialTheme.typography.headlineMedium,fontWeight=FontWeight.Bold);Text("${jobs.size} available source links · Verify details before applying");Button(onClick={tab=1}){Text("Explore jobs")}}}}
     item{Row(horizontalArrangement=Arrangement.spacedBy(12.dp)){Box(Modifier.weight(1f)){Panel{Text("${saved.size}",style=MaterialTheme.typography.headlineLarge);Text("Saved jobs");TextButton(onClick={screen="Saved"}){Text("View")}}};Box(Modifier.weight(1f)){Panel{Text("${applied.size}",style=MaterialTheme.typography.headlineLarge);Text("Applications");TextButton(onClick={tab=3}){Text("Track")}}}}}
     if(screen=="Saved"){items(jobs.filter{it.url in saved}){JobCard(it){selected=it}}}else{item{Heading("Latest notices","Retrieved from recruitment websites")};if(loading)item{LinearProgressIndicator(Modifier.fillMaxWidth())};if(message.isNotEmpty())item{Text(message)};items(jobs.take(8)){JobCard(it){selected=it}}}
     item{OutlinedButton(onClick={refresh()},modifier=Modifier.fillMaxWidth()){Text("Refresh recruitment notices")}}
    }else if(tab==1){
     item{Heading("Explore jobs","Search recruitment notices");OutlinedTextField(search,{search=it},label={Text("Search by keyword")},leadingIcon={Icon(Icons.Default.Search,null)},modifier=Modifier.fillMaxWidth(),singleLine=true)}
     item{Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(8.dp)){(listOf("All")+sources.keys).forEach{FilterChip(source==it,{source=it},{Text(it)})}}}
     item{Row(verticalAlignment=Alignment.CenterVertically){Text(if(sort)"Title A–Z" else "Source order",Modifier.weight(1f));TextButton(onClick={sort=!sort}){Text("Sort")};TextButton(onClick={refresh()}){Text("Refresh")}};if(loading)LinearProgressIndicator(Modifier.fillMaxWidth());if(message.isNotEmpty())Text(message)}
     val filtered=jobs.filter{(source=="All"||it.source==source)&&it.title.contains(search,true)}.let{if(sort)it.sortedBy{j->j.title.lowercase()}else it}
     if(filtered.isEmpty())item{Panel{Text("No matching links");Text("Try different keywords or visit a source below.")}}
     items(filtered){JobCard(it){selected=it}}
     item{Heading("Recruitment websites","Open the original source");sources.forEach{(n,u)->TextButton(onClick={open(u)}){Text(n)}}}
    }else if(tab==2){
     item{Heading("Prepare","Official study resources and practice")}
     items(listOf(Triple("SSC","Syllabus, notices and exam resources","https://ssc.gov.in/"),Triple("UPSC","Previous question papers","https://upsc.gov.in/examinations/previous-question-papers"),Triple("NCERT","Free textbooks","https://ncert.nic.in/textbook.php"),Triple("SWAYAM","Open online courses","https://swayam.gov.in/"),Triple("IBPS","Banking exam information","https://www.ibps.in/"))){(n,d,u)->Panel{Text(n,fontWeight=FontWeight.Bold,fontSize=20.sp);Text(d);TextButton(onClick={open(u)}){Text("Open resource")}}}
     item{Practice()}
    }else if(tab==3){
     item{Heading("Applications","Track applications you have submitted");if(applied.isEmpty())Text("No applications yet. Mark a job as applied after completing its official form.")}
     items(applied.toList()){url->Panel{Text(jobs.find{it.url==url}?.title?:url,fontWeight=FontWeight.Bold);Text("Manually marked as applied");TextButton(onClick={open(url)}){Text("Open notice")};TextButton(onClick={applied=applied-url;store.set("applied",applied.joinToString("\n"))}){Text("Remove")}}}
    }else{
     item{Heading("Your profile","Your information stays on this device");Profile()}
     item{Panel{Text("Resume centre",fontWeight=FontWeight.Bold);Text("Create and export multiple PDF resumes.");Button(onClick={screen="Resumes"}){Text("Manage resumes")}}}
     item{Text("JobSathi is independent and not affiliated with any government authority. Always verify recruitment details on official websites.",style=MaterialTheme.typography.bodySmall)}
    }
   }
  }
 }
 @Composable fun Heading(title:String,subtitle:String){Column(verticalArrangement=Arrangement.spacedBy(4.dp)){Text(title,style=MaterialTheme.typography.headlineMedium,fontWeight=FontWeight.Bold);Text(subtitle,style=MaterialTheme.typography.bodyMedium,color=MaterialTheme.colorScheme.onSurfaceVariant)}}
 @Composable fun Panel(content:@Composable ColumnScope.()->Unit){Card(shape=RoundedCornerShape(24.dp),colors=CardDefaults.cardColors(containerColor=MaterialTheme.colorScheme.surfaceContainerLow)){Column(Modifier.fillMaxWidth().padding(18.dp),verticalArrangement=Arrangement.spacedBy(10.dp),content=content)}}
 @Composable fun JobCard(j:Job,click:()->Unit){Card(onClick=click,shape=RoundedCornerShape(22.dp)){Column(Modifier.fillMaxWidth().padding(18.dp),verticalArrangement=Arrangement.spacedBy(8.dp)){Text(j.source.uppercase(),style=MaterialTheme.typography.labelMedium,color=MaterialTheme.colorScheme.primary);Text(j.title,style=MaterialTheme.typography.titleMedium,fontWeight=FontWeight.SemiBold);Text("Read source notice  →",color=MaterialTheme.colorScheme.primary)}}}
 @Composable fun Profile(){val fields=listOf("Name","Email","Phone","Date of birth","Category","State","Education","Skills","Experience","Preferred jobs");Panel{fields.forEach{f->var v by remember{mutableStateOf(store.get(f))};OutlinedTextField(v,{v=it;store.set(f,it)},label={Text(f)},modifier=Modifier.fillMaxWidth())};Text("Changes saved locally.")}}
 @Composable fun ResumeEditor(){
  var title by remember{mutableStateOf("My resume")}
  var body by remember{mutableStateOf(listOf("Name","Email","Phone","Education","Skills","Experience").joinToString("\n"){it+": "+store.get(it)})}
  var entries by remember{mutableStateOf(store.get("resumes").split("\n").filter{it.isNotBlank()})}
  val export=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/pdf")){uri->if(uri!=null)runCatching{contentResolver.openOutputStream(uri)?.use{out->val pdf=PdfDocument();val paint=Paint();paint.textSize=14f;val lines=body.lines().flatMap{it.chunked(80)};for((i,chunk) in lines.chunked(36).withIndex()){val page=pdf.startPage(PdfDocument.PageInfo.Builder(595,842,i+1).create());page.canvas.drawText(title.take(65),40f,45f,paint);chunk.forEachIndexed{n,line->page.canvas.drawText(line,40f,78f+n*20,paint)};pdf.finishPage(page)};pdf.writeTo(out);pdf.close()}}}
  val import=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()){uri->if(uri!=null){runCatching{contentResolver.takePersistableUriPermission(uri,Intent.FLAG_GRANT_READ_URI_PERMISSION)};store.set("imported",uri.toString())}}
  Panel{Heading("Resume centre","Create, save and export");OutlinedTextField(title,{title=it.replace("\n","")},label={Text("Resume name")},modifier=Modifier.fillMaxWidth());OutlinedTextField(body,{body=it},label={Text("Resume content")},modifier=Modifier.fillMaxWidth(),minLines=6);Button(onClick={if(title.isNotBlank()){store.set("resume:"+title,body);entries=(entries+title).distinct();store.set("resumes",entries.joinToString("\n"))}}){Text("Save resume")};OutlinedButton(onClick={export.launch(title+".pdf")}){Text("Export PDF")};OutlinedButton(onClick={import.launch(arrayOf("application/pdf"))}){Text("Import existing PDF")};entries.forEach{n->Row{TextButton(onClick={title=n;body=store.get("resume:"+n)}){Text(n)};TextButton(onClick={entries=entries-n;store.set("resumes",entries.joinToString("\n"));store.set("resume:"+n,"")}){Text("Delete")}}}}
 }
 @Composable fun Practice(){val qs=listOf(Triple("What is 25% of 240?",listOf("40","60","80"),1),Triple("Which memory is volatile?",listOf("RAM","ROM","SSD"),0),Triple("Find the next term: 2, 4, 8, 16",listOf("18","24","32"),2));var i by remember{mutableIntStateOf(0)};var answer by remember{mutableIntStateOf(-1)};Panel{Text("Quick practice",style=MaterialTheme.typography.titleLarge);Text("Original sample questions • ${i+1}/${qs.size}");val q=qs[i];Text(q.first);q.second.forEachIndexed{n,o->OutlinedButton(onClick={answer=n},modifier=Modifier.fillMaxWidth()){Text(o)}};if(answer!=-1){Text(if(answer==q.third)"Correct!" else "Correct answer: "+q.second[q.third]);Button(onClick={i=(i+1)%qs.size;answer=-1}){Text("Next question")}}}}
}
