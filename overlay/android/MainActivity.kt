package com.example.job_finder_app

import android.Manifest
import android.content.pm.PackageManager
import android.provider.Settings
import android.app.*
import android.app.job.*
import android.content.*
import android.graphics.*
import android.graphics.pdf.PdfDocument
import android.net.Uri
import android.os.*
import android.provider.OpenableColumns
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import org.xmlpull.v1.XmlPullParser
import android.util.Xml
import java.net.URL

class MainActivity: FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var notificationRequest: MethodChannel.Result? = null
    private var resume = ""
    private val prefs get() = getSharedPreferences("jobsathi", MODE_PRIVATE)
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger,"jobsathi/native").setMethodCallHandler { call, result ->
            try {
                when(call.method) {
                    "load" -> { schedule(this,prefs.getBoolean("alerts",true)); result.success(prefs.getString("state","{}")) }
                    "backgroundAlerts" -> { val raw=prefs.getString("backgroundAlerts","[]")?: "[]";val arr=org.json.JSONArray(raw);val resultList=(0 until arr.length()).map{arr.getString(it)};prefs.edit().remove("backgroundAlerts").apply();result.success(resultList) }
                    "themeGet" -> result.success(prefs.getString("appearance","system"))
                    "themeSet" -> { prefs.edit().putString("appearance",call.arguments as String).apply(); result.success(null) }
                    "save" -> { prefs.edit().putString("state",call.arguments as String).apply(); result.success(null) }
                    "open" -> { startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(call.arguments as String))); result.success(null) }
                    "notificationsAllowed" -> result.success(notificationsAllowed(this))
                    "requestNotifications" -> requestNotifications(result)
                    "notificationSettings" -> {
                        val settings = if(Build.VERSION.SDK_INT >= 26) Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName) else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                        startActivity(settings); result.success(null)
                    }
                    "notify" -> { showAlert(this,call.arguments as String); result.success(null) }
                    "schedule" -> { val enabled=call.arguments as Boolean; prefs.edit().putBoolean("alerts",enabled).apply(); schedule(this,enabled); result.success(null) }
                    "voice" -> { launch(result, Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM), 40) }
                    "pick" -> { launch(result, Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*").addCategory(Intent.CATEGORY_OPENABLE).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION),41) }
                    "document" -> { val u=Uri.parse(call.arguments as String); startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(u,contentResolver.getType(u)).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)); result.success(null) }
                    "resume" -> { resume=call.arguments as String; launch(result,Intent(Intent.ACTION_CREATE_DOCUMENT).setType("application/pdf").addCategory(Intent.CATEGORY_OPENABLE).putExtra(Intent.EXTRA_TITLE,"Olive-Resume.pdf"),42) }
                    else -> result.notImplemented()
                }
            } catch(e:Exception) { if(pending===result)pending=null;result.error("ACTION",e.message,null) }
        }
    }
    private fun requestNotifications(result: MethodChannel.Result) {
        if (notificationsAllowed(this)) { result.success(true); return }
        if (Build.VERSION.SDK_INT < 33 || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            result.success(false); return
        }
        if (notificationRequest != null) { result.error("BUSY", "A permission request is already open", null); return }
        notificationRequest = result
        try {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 73)
        } catch (e: Exception) {
            notificationRequest = null
            result.error("PERMISSION", e.message, null)
        }
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 73) {
            notificationRequest?.success(notificationsAllowed(this))
            notificationRequest = null
        }
    }
    private fun launch(r:MethodChannel.Result,i:Intent,code:Int) {
        if(pending!=null){r.error("BUSY","Another action is open",null);return}
        pending=r;startActivityForResult(i,code)
    }
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?) {
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode !in 40..42)return
        val r=pending?:return;pending=null
        if(resultCode!=Activity.RESULT_OK){r.success(null);return}
        try {
            when(requestCode){
                40 -> r.success(data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull())
                41 -> {
                    val uri=data?.data?:throw Exception("Missing file")
                    contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    var name="Document"
                    contentResolver.query(uri,arrayOf(OpenableColumns.DISPLAY_NAME),null,null,null)?.use{if(it.moveToFirst()) name=it.getString(0)}
                    r.success(name.replace("|"," ")+"|"+uri.toString())
                }
                42 -> { val u=data?.data?:throw Exception("Missing destination");writeResume(u);r.success(true) }
            }
        }catch(e:Exception){r.error("FILE",e.message,null)}
    }
    private fun writeResume(uri:Uri){
        val profile=JSONObject(resume)
        val pdf=PdfDocument()
        val paint=Paint(Paint.ANTI_ALIAS_FLAG)
        var number=1
        var page=pdf.startPage(PdfDocument.PageInfo.Builder(595,842,number).create())
        var y=48f
        fun line(t:String,size:Float,bold:Boolean=false){
            paint.color=Color.BLACK;paint.textSize=size;paint.typeface=if(bold)Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            var remaining=t.trim()
            while(remaining.isNotEmpty()){
                if(y>780){pdf.finishPage(page);number++;page=pdf.startPage(PdfDocument.PageInfo.Builder(595,842,number).create());y=48f}
                var count=paint.breakText(remaining,true,499f,null).coerceAtLeast(1)
                if(count<remaining.length){val p=remaining.substring(0,count).lastIndexOf(' ');if(p>0)count=p}
                page.canvas.drawText(remaining.substring(0,count),48f,y,paint)
                remaining=remaining.substring(count).trimStart();y+=size+7
            }
        }
        line(profile.optString("Full name"),27f,true)
        line(listOf("Email","Phone","State").map{profile.optString(it)}.filter{it.isNotBlank()}.joinToString("  |  "),12f)
        y+=18
        for(key in listOf("Qualification","University / School","Graduation year","Skills","Experience","Preferred roles")){
            val v=profile.optString(key);if(v.isNotBlank()){line(key,15f,true);line(v,12f);y+=12}
        }
        pdf.finishPage(page)
        try{contentResolver.openOutputStream(uri)?.use{pdf.writeTo(it)}?:throw Exception("Cannot write PDF")}finally{pdf.close()}
    }
}
fun schedule(context:Context,enabled:Boolean){
    val js=context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
    if(!enabled){js.cancel(730);return}
    val manager=context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    if(Build.VERSION.SDK_INT>=26)manager.createNotificationChannel(NotificationChannel("vacancy","Job alerts",NotificationManager.IMPORTANCE_DEFAULT))
    if(js.getPendingJob(730)==null)js.schedule(JobInfo.Builder(730,ComponentName(context,VacancyService::class.java)).setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).setPeriodic(60*60*1000L).setPersisted(true).build())
}
fun notificationsAllowed(context: Context): Boolean {
    if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
    val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    return Build.VERSION.SDK_INT < 24 || manager.areNotificationsEnabled()
}
fun showAlert(context:Context,message:String){
    if (!notificationsAllowed(context)) return
    val manager=context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    if(Build.VERSION.SDK_INT>=26)manager.createNotificationChannel(NotificationChannel("vacancy","Job alerts",NotificationManager.IMPORTANCE_DEFAULT))
    val intent=PendingIntent.getActivity(context,0,Intent(context,MainActivity::class.java),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    val b=if(Build.VERSION.SDK_INT>=26)Notification.Builder(context,"vacancy") else Notification.Builder(context)
    manager.notify(730,b.setSmallIcon(R.drawable.olive_notification).setContentTitle("Olive").setContentText(message).setContentIntent(intent).setAutoCancel(true).build())
}
class VacancyService:JobService(){
    @Volatile private var stopped=false
    override fun onStartJob(params:JobParameters):Boolean{
        stopped=false
        Thread{
            try{
                val prefs=getSharedPreferences("jobsathi",Context.MODE_PRIVATE)
                if(prefs.getBoolean("alerts",true)){
                    val links=mutableSetOf<String>()
                    for(url in listOf("https://www.freejobalert.com/feed/","https://www.indgovtjobs.in/feeds/posts/default?alt=rss")){
                        try{
                            val conn=URL(url).openConnection();conn.connectTimeout=12000;conn.readTimeout=15000;conn.setRequestProperty("User-Agent","Olive/1.0 RSS Reader")
                            conn.getInputStream().use{input->
                                val parser=Xml.newPullParser();parser.setInput(input,null)
                                var inside=false
                                while(parser.eventType!=XmlPullParser.END_DOCUMENT){
                                    if(parser.eventType==XmlPullParser.START_TAG){if(parser.name=="item")inside=true else if(inside&&parser.name=="link")links.add(parser.nextText())}
                                    if(parser.eventType==XmlPullParser.END_TAG&&parser.name=="item")inside=false
                                    parser.next()
                                }
                            }
                        }catch(_:Exception){}
                    }
                    for(board in listOf("cred","100ms","jumpcloud","drivetrain","acceldata","entrata","saviynt")){
                        if(stopped)break
                        try{
                            val conn=URL("https://api.lever.co/v0/postings/$board?mode=json").openConnection()
                            conn.connectTimeout=12000;conn.readTimeout=15000
                            val data=org.json.JSONArray(conn.getInputStream().bufferedReader().use{it.readText()})
                            for(i in 0 until data.length()){
                                val job=data.optJSONObject(i)?:continue
                                val category=job.optJSONObject("categories")?:continue
                                val location=category.optString("location")+" "+category.optString("allLocations")
                                if(Regex("\\b(india|bengaluru|bangalore|mumbai|delhi|gurugram|gurgaon|noida|hyderabad|pune|chennai|kolkata|ahmedabad|chandigarh|mohali|kochi|jaipur|indore|worldwide|anywhere)\\b",RegexOption.IGNORE_CASE).containsMatchIn(location)){
                                    val url=job.optString("hostedUrl")
                                    if(url.startsWith("https://"))links.add(url)
                                }
                            }
                        }catch(_:Exception){}
                    }
                    if(links.isNotEmpty()&&!stopped){
                        val seen=prefs.getStringSet("seen",emptySet())?:emptySet()
                        val count=links.count{!seen.contains(it)}
                        if(seen.isNotEmpty()&&count>0){
                            val message="$count new recruitment updates"
                            showAlert(this,message)
                            val arr=org.json.JSONArray(prefs.getString("backgroundAlerts","[]")?:"[]")
                            arr.put(message+" • "+java.text.SimpleDateFormat("yyyy-MM-dd HH:mm",java.util.Locale.US).format(java.util.Date()))
                            prefs.edit().putString("backgroundAlerts",arr.toString()).apply()
                        }
                        prefs.edit().putStringSet("seen",(seen+links).toList().takeLast(3000).toSet()).apply()
                    }
                }
            }finally{if(!stopped)jobFinished(params,false)}
        }.start()
        return true
    }
    override fun onStopJob(params:JobParameters):Boolean{stopped=true;return true}
}
