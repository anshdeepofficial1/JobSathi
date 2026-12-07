package com.jobsathi.app
import android.app.*
import android.content.Context
import android.content.Intent
import androidx.work.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.concurrent.TimeUnit

class Alerts(ctx:Context, params:WorkerParameters):CoroutineWorker(ctx,params){
 override suspend fun doWork():Result=withContext(Dispatchers.IO){
  val s=Store(applicationContext)
  if(s.get("alerts","yes")!="yes") return@withContext Result.success()
  val latest=fetchJobs()
  if(latest.isEmpty()) return@withContext Result.retry()
  val before=s.jobs().map{it.url}.toSet()
  val fresh=latest.count{it.url !in before}
  s.cache(latest)
  if(before.isNotEmpty() && fresh>0){
   val nm=applicationContext.getSystemService(NotificationManager::class.java)
   nm.createNotificationChannel(NotificationChannel("jobs","Recruitment updates",NotificationManager.IMPORTANCE_DEFAULT))
   val pi=PendingIntent.getActivity(applicationContext,0,Intent(applicationContext,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE)
   runCatching{nm.notify(1,Notification.Builder(applicationContext,"jobs").setSmallIcon(android.R.drawable.ic_dialog_info).setContentTitle("New recruitment notices").setContentText("$fresh new links to review").setContentIntent(pi).setAutoCancel(true).build())}
  }
  Result.success()
 }
 companion object { fun schedule(c:Context){ WorkManager.getInstance(c).enqueueUniquePeriodicWork("recruitment-refresh",ExistingPeriodicWorkPolicy.KEEP,PeriodicWorkRequestBuilder<Alerts>(6,TimeUnit.HOURS).setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build()).build()) } }
}
