package com.jacolee.goldenmountain.spatial.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import com.pico.spatial.ui.design.Button
import com.pico.spatial.ui.design.PicoTheme
import com.pico.spatial.ui.design.Text
import com.pico.spatial.ui.design.TextField
import com.pico.spatial.ui.foundation.hover.spatialHoverEffect
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.jacolee.goldenmountain.spatial.data.MacBridgeClient
import com.jacolee.goldenmountain.spatial.data.PairingSession
import com.jacolee.goldenmountain.spatial.model.TelemetrySourceMode
import kotlinx.coroutines.launch

/**
 * One-click Mac Bridge pairing overlay (defaulting to DEMO mode per v1 plan).
 * Automatically scans `_goldenmountain._tcp.` over LAN via Android `NsdManager`.
 */
@Composable
fun AgentPairingSheet(
    sourceMode: TelemetrySourceMode,
    bridgeClient: MacBridgeClient,
    onPaired: (PairingSession) -> Unit,
    onUseDemo: () -> Unit,
    onDismiss: () -> Unit,
    modifier: Modifier = Modifier
) {
    val scope = rememberCoroutineScope()
    val discovered by bridgeClient.discovered.collectAsState()
    var baseUrl by remember { mutableStateOf("http://192.168.1.10:18765") }
    var pinCode by remember { mutableStateOf("") }
    var statusText by remember { mutableStateOf("当前默认使用 DEMO 演示数据；如需实时联动 Codex / Claude / AGY，请在 Mac 运行 tools/pico-bridge-server.py。") }

    DisposableEffect(Unit) {
        bridgeClient.startDiscovery()
        onDispose { bridgeClient.stopDiscovery() }
    }

    Column(
        modifier = modifier
            .fillMaxWidth(0.92f)
            .clip(RoundedCornerShape(22.dp))
            .background(Color(0xEE10172A))
            .border(1.dp, Color(0x55FFFFFF), RoundedCornerShape(22.dp))
            .padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text(
            text = "连接 Mac Agent（${sourceMode.badgeText}）",
            color = Color.White,
            style = PicoTheme.typography.titleMedium.copy(
                fontSize = 16.sp,
                fontWeight = FontWeight.SemiBold
            )
        )
        Text(
            text = statusText,
            color = Color(0xCCFFFFFF),
            style = PicoTheme.typography.bodySmall.copy(fontSize = 11.sp)
        )

        if (discovered.isNotEmpty()) {
            Text(
                text = "已发现的局域网 Mac：",
                color = Color(0xFF93C5FD),
                style = PicoTheme.typography.bodySmall.copy(fontSize = 11.sp)
            )
            discovered.forEach { mac ->
                SpatialInteractivePill(
                    text = "${mac.serviceName}  (${mac.host}:${mac.port})",
                    accent = Color(0xFF93C5FD),
                    selected = false,
                    modifier = Modifier.fillMaxWidth(),
                    verticalPadding = 9.dp
                ) {
                    baseUrl = "http://${mac.host}:${mac.port}"
                }
            }
        }

        Text(
            text = "Mac Bridge 地址",
            color = Color(0xCCFFFFFF),
            style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
        )
        TextField(
            value = baseUrl,
            onValueChange = { baseUrl = it },
            placeholder = { Text("http://192.168.1.10:18765") },
            singleLine = true,
            modifier = Modifier.fillMaxWidth()
        )
        Text(
            text = "6 位配对码",
            color = Color(0xCCFFFFFF),
            style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
        )
        TextField(
            value = pinCode,
            onValueChange = { pinCode = it.take(6) },
            placeholder = { Text("输入 6 位配对码") },
            singleLine = true,
            modifier = Modifier.fillMaxWidth()
        )

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Button(
                modifier = Modifier.clip(RoundedCornerShape(20.dp)).spatialHoverEffect(),
                onClick = {
                    scope.launch {
                        val result = bridgeClient.confirmPairing(baseUrl, pinCode)
                        result.onSuccess { onPaired(it) }
                            .onFailure { statusText = "配对失败：${it.message}" }
                    }
                }
            ) { Text("确认配对") }
            Button(
                modifier = Modifier.clip(RoundedCornerShape(20.dp)).spatialHoverEffect(),
                onClick = onUseDemo
            ) { Text("保持 DEMO") }
            Button(
                modifier = Modifier.clip(RoundedCornerShape(20.dp)).spatialHoverEffect(),
                onClick = onDismiss
            ) { Text("关闭") }
        }
    }
}
