package com.watchx.app.ui.screens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.watchx.app.core.Profile
import com.watchx.app.ui.AppState
import com.watchx.app.ui.Aurora
import com.watchx.app.ui.Avatar
import com.watchx.app.ui.EditableAvatar
import com.watchx.app.ui.rememberPhotoPicker
import com.watchx.app.ui.rememberPhotoPicker
import com.watchx.app.ui.EditableAvatar
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.ToastKind
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxField
import com.watchx.app.ui.WxIcon
import com.watchx.app.ui.WxSheet
import com.watchx.app.ui.pressable
import com.watchx.app.ui.theme.Wx
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Composable
private fun rememberImport(app: AppState): () -> Unit {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) scope.launch {
            val text = withContext(Dispatchers.IO) { runCatching { ctx.contentResolver.openInputStream(uri)?.use { it.readBytes().decodeToString() } }.getOrNull() }
            runCatching { app.store.import(text ?: "") }
                .onSuccess { app.toast("$it perfil(is) importado(s).", ToastKind.Success) }
                .onFailure { app.toast(it.message ?: "Arquivo inválido.", ToastKind.Error) }
        }
    }
    return { launcher.launch(arrayOf("application/json", "text/plain", "*/*")) }
}

@Composable
fun OnboardingScreen(app: AppState) {
    var name by remember { mutableStateOf("") }
    val import = rememberImport(app)
    val enter = remember { Animatable(0f) }
    LaunchedEffect(Unit) { enter.animateTo(1f, tween(900, easing = FastOutSlowInEasing)) }
    val t = rememberInfiniteTransition(label = "logo")
    val float by t.animateFloat(-8f, 8f, infiniteRepeatable(tween(2600), RepeatMode.Reverse), label = "f")
    val spin by t.animateFloat(0f, 360f, infiniteRepeatable(tween(18000, easing = LinearEasing)), label = "s")

    Box(Modifier.fillMaxSize().background(Wx.bg)) {
        Aurora(intensity = 1.4f)
        Column(
            Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().imePadding().verticalScroll(rememberScrollState()).padding(horizontal = 26.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Spacer(Modifier.height(56.dp))
            Box(Modifier.size(170.dp).graphicsLayer { alpha = enter.value; translationY = float; scaleX = 0.7f + 0.3f * enter.value; scaleY = scaleX }, contentAlignment = Alignment.Center) {
                Box(Modifier.size(170.dp).graphicsLayer { rotationZ = spin }.clip(RoundedCornerShape(56.dp)).border(1.dp, Color(0x33C2B4FF), RoundedCornerShape(56.dp)))
                Box(Modifier.size(128.dp).clip(RoundedCornerShape(42.dp)).background(Wx.cream), contentAlignment = Alignment.Center) { Logo(84.dp) }
            }
            Spacer(Modifier.height(34.dp))
            Column(Modifier.graphicsLayer { alpha = enter.value; translationY = (1f - enter.value) * 60f }, horizontalAlignment = Alignment.CenterHorizontally) {
                Text("BEM-VINDO AO", fontSize = 11.sp, letterSpacing = 2.sp, color = Wx.muted, style = MaterialTheme.typography.labelMedium)
                Spacer(Modifier.height(6.dp))
                Wordmark(44f)
                Spacer(Modifier.height(12.dp))
                Text(
                    buildAnnotatedString {
                        append("Seus complementos, seus filmes e a sua turma ")
                        withStyle(SpanStyle(color = Wx.lavender)) { append("no mesmo play") }
                        append(".")
                    },
                    style = MaterialTheme.typography.bodyLarge, color = Wx.muted, textAlign = TextAlign.Center,
                )
                Spacer(Modifier.height(36.dp))
                Text("Como quer ser chamado?", style = MaterialTheme.typography.titleMedium, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(10.dp))
                WxField(name, { name = it.take(30) }, "Seu nome ou apelido", icon = "user", onDone = { if (name.isNotBlank()) app.store.create(name) })
                Spacer(Modifier.height(14.dp))
                WxButton("Entrar no WatchX", { app.store.create(name.ifBlank { "Convidado" }) }, icon = "arrow", modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                WxButton("Importar perfis do site", import, style = BtnStyle.Ghost, icon = "download", modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(30.dp))
            }
        }
    }
}

@Composable
fun ProfilesScreen(app: AppState) {
    val data by app.store.data.collectAsState()
    var editing by remember { mutableStateOf<Profile?>(null) }
    var adding by remember { mutableStateOf(false) }
    val import = rememberImport(app)
    val scope = rememberCoroutineScope()
    Box(Modifier.fillMaxSize().background(Wx.bg)) {
        Aurora(intensity = 0.8f)
        Column(Modifier.fillMaxSize().statusBarsPadding().verticalScroll(rememberScrollState())) {
            SubHeader(app, "Perfis", "QUEM VAI ASSISTIR?")
            Spacer(Modifier.height(20.dp))
            FlowRow(
                Modifier.fillMaxWidth().padding(horizontal = 20.dp),
                horizontalArrangement = Arrangement.spacedBy(18.dp, Alignment.CenterHorizontally),
                verticalArrangement = Arrangement.spacedBy(22.dp),
            ) {
                data.profiles.forEachIndexed { i, p ->
                    val appear = remember { Animatable(0f) }
                    LaunchedEffect(Unit) { delay(i * 60L); appear.animateTo(1f, spring(dampingRatio = 0.6f, stiffness = 300f)) }
                    val active = p.id == data.activeId
                    Column(
                        Modifier.width(96.dp).graphicsLayer { alpha = appear.value; scaleX = 0.6f + 0.4f * appear.value; scaleY = scaleX }
                            .pressable({ app.store.select(p.id); scope.launch { delay(120); app.back(); app.toast("Olá, ${p.name}!") } }),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Box {
                            Box(Modifier.clip(RoundedCornerShape(30.dp)).border(if (active) 3.dp else 0.dp, Wx.lavender, RoundedCornerShape(30.dp)).padding(4.dp)) {
                                Avatar(p.name, Wx.parse(p.color), 82.dp, photo = p.photo)
                            }
                            Box(
                                Modifier.align(Alignment.BottomEnd).size(30.dp).clip(CircleShape).background(Wx.raised).border(1.dp, Wx.line, CircleShape)
                                    .pressable({ editing = p }, scaleDown = 0.8f),
                                contentAlignment = Alignment.Center,
                            ) { WxIcon("edit", size = 13.dp, tint = Wx.text) }
                        }
                        Spacer(Modifier.height(8.dp))
                        Text(p.name, style = MaterialTheme.typography.titleSmall, maxLines = 1)
                        if (active) Text("ativo", style = MaterialTheme.typography.bodySmall, color = Wx.lavender)
                    }
                }
                if (data.profiles.size < 10) Column(Modifier.width(96.dp).pressable({ adding = true }), horizontalAlignment = Alignment.CenterHorizontally) {
                    Box(
                        Modifier.padding(4.dp).size(82.dp).clip(RoundedCornerShape(26.dp)).border(1.5.dp, Wx.line, RoundedCornerShape(26.dp)).background(Color(0x0DFFFFFF)),
                        contentAlignment = Alignment.Center,
                    ) { WxIcon("plus", size = 28.dp, tint = Wx.muted) }
                    Spacer(Modifier.height(8.dp))
                    Text("Novo perfil", style = MaterialTheme.typography.titleSmall, color = Wx.muted)
                }
            }
            Spacer(Modifier.height(36.dp))
            Text(
                "Cada perfil tem sua lista, seu histórico, seus complementos e sua identidade nas salas.",
                style = MaterialTheme.typography.bodyMedium, color = Wx.muted, textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth().padding(horizontal = 40.dp),
            )
            Spacer(Modifier.height(16.dp))
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
                WxButton("Importar", import, style = BtnStyle.Ghost, icon = "download", small = true)
            }
        }
    }
    if (adding) {
        var n by remember { mutableStateOf("") }
        WxSheet("Novo perfil", { adding = false }) {
            WxField(n, { n = it.take(30) }, "Nome do perfil", icon = "user", onDone = { app.store.create(n); adding = false })
            Spacer(Modifier.height(12.dp))
            WxButton("Criar e entrar", { app.store.create(n); adding = false; app.back() }, icon = "check", modifier = Modifier.fillMaxWidth())
        }
    }
    val pickPhoto = rememberPhotoPicker(app) { editing?.id }
    editing?.let { e ->
        val p = data.profiles.firstOrNull { it.id == e.id } ?: e
        var n by remember(p.id) { mutableStateOf(p.name) }
        var confirm by remember(p.id) { mutableStateOf(false) }
        WxSheet("Editar perfil", { editing = null }) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                EditableAvatar(n.ifBlank { p.name }, Wx.parse(p.color), p.photo, 72.dp, pickPhoto)
                Spacer(Modifier.width(16.dp))
                Column(Modifier.weight(1f)) {
                    WxButton(if (p.photo == null) "Escolher foto" else "Trocar foto", pickPhoto, style = BtnStyle.Secondary, icon = "image", small = true)
                    androidx.compose.animation.AnimatedVisibility(p.photo != null) {
                        WxButton("Remover foto", { app.store.setPhoto(p.id, null) }, style = BtnStyle.Ghost, icon = "trash", small = true)
                    }
                }
            }
            Spacer(Modifier.height(16.dp))
            WxField(n, { n = it.take(30) }, "Nome", icon = "user")
            Spacer(Modifier.height(12.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                com.watchx.app.core.PROFILE_COLORS.forEach { c ->
                    Box(
                        Modifier.size(34.dp).clip(CircleShape).background(Wx.parse(c)).border(if (c.equals(p.color, true)) 3.dp else 0.dp, Color.White, CircleShape)
                            .pressable({ app.store.updateProfile(p.id) { it.copy(color = c) }; editing = p.copy(color = c) }, scaleDown = 0.85f)
                    )
                }
            }
            Spacer(Modifier.height(16.dp))
            WxButton("Salvar", { app.store.updateProfile(p.id) { it.copy(name = n.trim().ifEmpty { it.name }) }; editing = null }, icon = "check", modifier = Modifier.fillMaxWidth())
            Spacer(Modifier.height(8.dp))
            if (data.profiles.size > 1) {
                WxButton(if (confirm) "Toque de novo para apagar" else "Apagar perfil", {
                    if (confirm) { app.store.deleteProfile(p.id); editing = null } else confirm = true
                }, style = BtnStyle.Danger, icon = "trash", modifier = Modifier.fillMaxWidth())
            }
        }
    }
}
