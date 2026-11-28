package com.chathushka.workouts

import android.content.Context
import android.content.Intent
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.*
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.layout.*
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver
import java.util.Calendar

class TodayWorkoutWidget : GlanceAppWidget() {

    override val stateDefinition = HomeWidgetGlanceStateDefinition()

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            val state = currentState<HomeWidgetGlanceState>()
            val prefs = state.preferences

            val todayWorkoutNames = prefs.getString("today_workout_names", null) ?: ""
            val todayWorkoutProgress = prefs.getString("today_workout_progress", null) ?: ""
            val todayTotalExercises = prefs.getString("today_total_exercises", null) ?: ""
            val todayCompletedExercises = prefs.getString("today_completed_exercises", null) ?: ""
            val isActiveSession = prefs.getBoolean("is_active_session", false)
            val activeSessionName = prefs.getString("active_session_name", null) ?: ""
            val activeSessionDuration = prefs.getString("active_session_duration", null) ?: ""
            val userName = prefs.getString("widget_user_name", null) ?: "Champ"

            val names = todayWorkoutNames.split("|").filter { it.isNotEmpty() }
            val progressList = todayWorkoutProgress.split("|").filter { it.isNotEmpty() }
            val totalList = todayTotalExercises.split("|").filter { it.isNotEmpty() }
            val completedList = todayCompletedExercises.split("|").filter { it.isNotEmpty() }

            val calendar = Calendar.getInstance()
            val hour = calendar.get(Calendar.HOUR_OF_DAY)
            val greeting = when {
                hour < 12 -> "Good Morning"
                hour < 17 -> "Good Afternoon"
                else -> "Good Evening"
            }

            WidgetContent(
                greeting = greeting,
                userName = userName,
                workoutNames = names,
                progressList = progressList,
                totalList = totalList,
                completedList = completedList,
                isActiveSession = isActiveSession,
                activeSessionName = activeSessionName,
                activeSessionDuration = activeSessionDuration
            )
        }
    }

    @Composable
    private fun WidgetContent(
        greeting: String,
        userName: String,
        workoutNames: List<String>,
        progressList: List<String>,
        totalList: List<String>,
        completedList: List<String>,
        isActiveSession: Boolean,
        activeSessionName: String,
        activeSessionDuration: String
    ) {
        Box(
            modifier = GlanceModifier
                .fillMaxSize()
                .cornerRadius(24.dp)
                .background(Color(0xFF0A0A0A))
                .clickable(actionStartActivity<MainActivity>())
                .padding(16.dp)
        ) {
            Column(
                modifier = GlanceModifier.fillMaxSize(),
                verticalAlignment = Alignment.Top
            ) {
                // Header row with greeting
                Row(
                    modifier = GlanceModifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = GlanceModifier.defaultWeight()) {
                        Text(
                            text = greeting,
                            style = TextStyle(
                                color = ColorProvider(Color(0xFF8E8E93)),
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Medium
                            )
                        )
                        Text(
                            text = userName,
                            style = TextStyle(
                                color = ColorProvider(Color.White),
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Bold
                            )
                        )
                    }
                    // Live indicator when session is active
                    if (isActiveSession) {
                        Box(
                            modifier = GlanceModifier
                                .cornerRadius(8.dp)
                                .background(Color(0xFF1A3A1A))
                                .padding(horizontal = 10.dp, vertical = 4.dp)
                        ) {
                            Text(
                                text = "● LIVE",
                                style = TextStyle(
                                    color = ColorProvider(Color(0xFF4CD964)),
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Bold
                                )
                            )
                        }
                    }
                }

                Spacer(modifier = GlanceModifier.height(12.dp))

                if (isActiveSession && activeSessionName.isNotEmpty()) {
                    // Active session card
                    Box(
                        modifier = GlanceModifier
                            .fillMaxWidth()
                            .cornerRadius(16.dp)
                            .background(Color(0xFF1A1A1A))
                            .padding(12.dp)
                    ) {
                        Column {
                            Text(
                                text = activeSessionName,
                                style = TextStyle(
                                    color = ColorProvider(Color.White),
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.Bold
                                )
                            )
                            Spacer(modifier = GlanceModifier.height(4.dp))
                            Text(
                                text = "In progress • $activeSessionDuration",
                                style = TextStyle(
                                    color = ColorProvider(Color(0xFF4CD964)),
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.Medium
                                )
                            )
                        }
                    }
                } else if (workoutNames.isNotEmpty()) {
                    // Scheduled workouts
                    for (i in workoutNames.indices) {
                        if (i > 1) break // Show max 2 workouts
                        val name = workoutNames[i]
                        val total = totalList.getOrNull(i)?.toIntOrNull() ?: 0
                        val completed = completedList.getOrNull(i)?.toIntOrNull() ?: 0

                        Box(
                            modifier = GlanceModifier
                                .fillMaxWidth()
                                .cornerRadius(14.dp)
                                .background(Color(0xFF1A1A1A))
                                .padding(12.dp)
                        ) {
                            Row(
                                modifier = GlanceModifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = GlanceModifier.defaultWeight()) {
                                    Text(
                                        text = name,
                                        style = TextStyle(
                                            color = ColorProvider(Color.White),
                                            fontSize = 15.sp,
                                            fontWeight = FontWeight.Bold
                                        ),
                                        maxLines = 1
                                    )
                                    Spacer(modifier = GlanceModifier.height(2.dp))
                                    Text(
                                        text = if (total > 0) "$completed of $total exercises" else "No exercises yet",
                                        style = TextStyle(
                                            color = ColorProvider(Color(0xFF8E8E93)),
                                            fontSize = 12.sp
                                        )
                                    )
                                }
                                if (total > 0) {
                                    Box(
                                        modifier = GlanceModifier
                                            .cornerRadius(8.dp)
                                            .background(
                                                if (completed == total && total > 0) Color(0xFF1A3A1A)
                                                else Color(0xFF2C2C2E)
                                            )
                                            .padding(horizontal = 10.dp, vertical = 4.dp)
                                    ) {
                                        Text(
                                            text = if (completed == total && total > 0) "✓ Done"
                                                   else "$completed/$total",
                                            style = TextStyle(
                                                color = ColorProvider(
                                                    if (completed == total && total > 0) Color(0xFF4CD964)
                                                    else Color.White
                                                ),
                                                fontSize = 13.sp,
                                                fontWeight = FontWeight.Bold
                                            )
                                        )
                                    }
                                }
                            }
                        }
                        if (i < workoutNames.size - 1 && i < 1) {
                            Spacer(modifier = GlanceModifier.height(8.dp))
                        }
                    }
                } else {
                    // Rest day
                    Box(
                        modifier = GlanceModifier
                            .fillMaxWidth()
                            .cornerRadius(14.dp)
                            .background(Color(0xFF1A1A1A))
                            .padding(14.dp)
                    ) {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            modifier = GlanceModifier.fillMaxWidth()
                        ) {
                            Text(
                                text = "🏖️ Rest Day",
                                style = TextStyle(
                                    color = ColorProvider(Color.White),
                                    fontSize = 16.sp,
                                    fontWeight = FontWeight.Bold
                                )
                            )
                            Spacer(modifier = GlanceModifier.height(2.dp))
                            Text(
                                text = "No workouts scheduled",
                                style = TextStyle(
                                    color = ColorProvider(Color(0xFF8E8E93)),
                                    fontSize = 12.sp
                                )
                            )
                        }
                    }
                }
            }
        }
    }
}

class TodayWorkoutWidgetReceiver : BootAwareHomeWidgetReceiver<TodayWorkoutWidget>() {
    override val glanceAppWidget = TodayWorkoutWidget()
}
