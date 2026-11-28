package com.chathushka.workouts

import android.content.Context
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

class WeeklyStatsWidget : GlanceAppWidget() {

    override val stateDefinition = HomeWidgetGlanceStateDefinition()

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            val state = currentState<HomeWidgetGlanceState>()
            val prefs = state.preferences

            val weeklyCount = prefs.getInt("weekly_session_count", 0)
            val monthlyCount = prefs.getInt("monthly_session_count", 0)
            val totalSessions = prefs.getInt("total_sessions", 0)
            val avgDuration = prefs.getInt("avg_session_duration", 0)
            val totalWorkoutDays = prefs.getInt("total_workout_days", 0)
            val totalExercises = prefs.getInt("total_exercises", 0)
            val currentStreak = prefs.getInt("current_streak", 0)

            WidgetContent(
                weeklyCount = weeklyCount,
                monthlyCount = monthlyCount,
                totalSessions = totalSessions,
                avgDuration = avgDuration,
                totalWorkoutDays = totalWorkoutDays,
                totalExercises = totalExercises,
                currentStreak = currentStreak
            )
        }
    }

    @Composable
    private fun WidgetContent(
        weeklyCount: Int,
        monthlyCount: Int,
        totalSessions: Int,
        avgDuration: Int,
        totalWorkoutDays: Int,
        totalExercises: Int,
        currentStreak: Int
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
                // Header
                Row(
                    modifier = GlanceModifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "My Workouts",
                        style = TextStyle(
                            color = ColorProvider(Color.White),
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Bold
                        ),
                        modifier = GlanceModifier.defaultWeight()
                    )
                    if (currentStreak > 0) {
                        Box(
                            modifier = GlanceModifier
                                .cornerRadius(8.dp)
                                .background(Color(0xFF2A1A00))
                                .padding(horizontal = 8.dp, vertical = 3.dp)
                        ) {
                            Text(
                                text = "🔥 $currentStreak day${if (currentStreak > 1) "s" else ""}",
                                style = TextStyle(
                                    color = ColorProvider(Color(0xFFFF9500)),
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Bold
                                )
                            )
                        }
                    }
                }

                Spacer(modifier = GlanceModifier.height(14.dp))

                // Stats grid - 2x2
                Row(modifier = GlanceModifier.fillMaxWidth()) {
                    // This Week
                    Box(
                        modifier = GlanceModifier
                            .defaultWeight()
                            .cornerRadius(14.dp)
                            .background(Color(0xFF1A1A1A))
                            .padding(12.dp)
                    ) {
                        Column {
                            Text(
                                text = weeklyCount.toString(),
                                style = TextStyle(
                                    color = ColorProvider(Color.White),
                                    fontSize = 24.sp,
                                    fontWeight = FontWeight.Bold
                                )
                            )
                            Text(
                                text = "This Week",
                                style = TextStyle(
                                    color = ColorProvider(Color(0xFF8E8E93)),
                                    fontSize = 11.sp
                                )
                            )
                        }
                    }

                    Spacer(modifier = GlanceModifier.width(8.dp))

                    // Avg Duration
                    Box(
                        modifier = GlanceModifier
                            .defaultWeight()
                            .cornerRadius(14.dp)
                            .background(Color(0xFF1A1A1A))
                            .padding(12.dp)
                    ) {
                        Column {
                            Text(
                                text = if (avgDuration > 0) "${avgDuration}m" else "—",
                                style = TextStyle(
                                    color = ColorProvider(Color.White),
                                    fontSize = 24.sp,
                                    fontWeight = FontWeight.Bold
                                )
                            )
                            Text(
                                text = "Avg Duration",
                                style = TextStyle(
                                    color = ColorProvider(Color(0xFF8E8E93)),
                                    fontSize = 11.sp
                                )
                            )
                        }
                    }
                }

                Spacer(modifier = GlanceModifier.height(8.dp))

                Row(modifier = GlanceModifier.fillMaxWidth()) {
                    // This Month
                    Box(
                        modifier = GlanceModifier
                            .defaultWeight()
                            .cornerRadius(14.dp)
                            .background(Color(0xFF1A1A1A))
                            .padding(12.dp)
                    ) {
                        Column {
                            Text(
                                text = monthlyCount.toString(),
                                style = TextStyle(
                                    color = ColorProvider(Color.White),
                                    fontSize = 24.sp,
                                    fontWeight = FontWeight.Bold
                                )
                            )
                            Text(
                                text = "This Month",
                                style = TextStyle(
                                    color = ColorProvider(Color(0xFF8E8E93)),
                                    fontSize = 11.sp
                                )
                            )
                        }
                    }

                    Spacer(modifier = GlanceModifier.width(8.dp))

                    // Total
                    Box(
                        modifier = GlanceModifier
                            .defaultWeight()
                            .cornerRadius(14.dp)
                            .background(Color(0xFF1A1A1A))
                            .padding(12.dp)
                    ) {
                        Column {
                            Text(
                                text = totalSessions.toString(),
                                style = TextStyle(
                                    color = ColorProvider(Color.White),
                                    fontSize = 24.sp,
                                    fontWeight = FontWeight.Bold
                                )
                            )
                            Text(
                                text = "Total Sessions",
                                style = TextStyle(
                                    color = ColorProvider(Color(0xFF8E8E93)),
                                    fontSize = 11.sp
                                )
                            )
                        }
                    }
                }
            }
        }
    }
}

class WeeklyStatsWidgetReceiver : BootAwareHomeWidgetReceiver<WeeklyStatsWidget>() {
    override val glanceAppWidget = WeeklyStatsWidget()
}
