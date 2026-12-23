package com.watchx.app.ui.screens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.watchx.app.BuildConfig
import com.watchx.app.core.AddonEntry
import com.watchx.app.core.CINEMETA
import com.watchx.app.core.DEFAULT_BROKER
import com.watchx.app.core.PROFILE_COLORS
import com.watchx.app.core.Settings
import com.watchx.app.ui.AppState
import com.watchx.app.ui.Avatar
import com.watchx.app.ui.EditableAvatar
import com.watchx.app.ui.rememberPhotoPicker
import com.watchx.app.ui.EditableAvatar
import com.watchx.app.ui.rememberPhotoPicker
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.Card
import com.watchx.app.ui.Divider
import com.watchx.app.ui.EmptyState
import com.watchx.app.ui.IconBtn
import com.watchx.app.ui.Img
import com.watchx.app.ui.Route
import com.watchx.app.ui.Tag
import com.watchx.app.ui.ToastKind
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxChip
import com.watchx.app.ui.WxField
import com.watchx.app.ui.WxIcon
import com.watchx.app.ui.WxSheet
import com.watchx.app.ui.pressable
import com.watchx.app.ui.theme.Wx
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Composable
fun SubHeader(app: AppState, title: String, eyebrow: String) {
    Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 14.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
        IconBtn("back", { app.back() })
        Spacer(Modifier.width(14.dp))
        Column {
            Text(eyebrow, fontSize = 10.sp, fontWeight = FontWeight.W800, letterSpacing = 1.5.sp, color = Wx.lavender)
            Text(title, style = MaterialTheme.typography.headlineSmall)
        }
    }
}

@Composable
private fun Section(title: String, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.padding(horizontal = 20.dp, vertical = 10.dp)) {
        Text(title.uppercase(), fontSize = 10.5.sp, fontWeight = FontWeight.W800, letterSpacing = 1.5.sp, color = Wx.faint, modifier = Modifier.padding(start = 4.dp, bottom = 8.dp))
        Card(padding = 0.dp, shape = RoundedCornerShape(24.dp), content = content)
    }
}

@Composable
private fun Row0(icon: String, title: String, subtitle: String? = null, onClick: (() -> Unit)? = null, trailing: @Composable (() -> Unit)? = null) {
    Row(
        Modifier.fillMaxWidth().let { if (onClick != null) it.pressable(onClick, scaleDown = 0.99f) else it }.padding(horizontal = 16.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(36.dp).clip(RoundedCornerShape(12.dp)).background(Wx.plum), contentAlignment = Alignment.Center) { WxIcon(icon, size = 17.dp, tint = Wx.lavender) }
        Spacer(Modifier.width(14.dp))
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.titleSmall)
            if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.bodySmall, color = Wx.muted)
        }
        if (trailing != null) { Spacer(Modifier.width(10.dp)); trailing() }
        else if (onClick != null) WxIcon("arrow", size = 16.dp, tint = Wx.faint)
    }
}

@Composable
private fun SwitchRow(icon: String, title: String, subtitle: String?, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row0(icon, title, subtitle, onClick = { onChange(!checked) }) {
        Switch(checked, onChange, colors = SwitchDefaults.colors(checkedTrackColor = Wx.primary, checkedThumbColor = Color.White, uncheckedTrackColor = Wx.surface, uncheckedBorderColor = Wx.line))
    }
}

@Composable
private fun TextSetting(icon: String, title: String, hint: String, value: String, placeholder: String, password: Boolean = false, onSave: (String) -> Unit) {
    var open by remember { mutableStateOf(false) }
    var v by remember(value) { mutableStateOf(value) }
    Row0(icon, title, if (value.isBlank()) hint else if (password) "••••••••" else value, onClick = { open = !open })
    AnimatedVisibility(open, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
        Column(Modifier.padding(start = 16.dp, end = 16.dp, bottom = 14.dp)) {
            WxField(v, { v = it }, placeholder, keyboard = KeyboardType.Uri, password = password, onDone = { onSave(v.trim()); open = false })
            Spacer(Modifier.height(8.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                WxButton("Salvar", { onSave(v.trim()); open = false }, small = true, icon = "check")
                if (value.isNotBlank()) WxButton("Limpar", { v = ""; onSave(""); open = false }, small = true, style = BtnStyle.Ghost)
            }
        }
    }
}

@Composable
fun SettingsScreen(app: AppState) {
    val data by app.store.data.collectAsState()
    val profile = data.profiles.firstOrNull { it.id == data.activeId } ?: return
    val s = profile.settings
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    fun set(t: (Settings) -> Settings) = app.store.settings(t)
    var editName by remember { mutableStateOf(false) }

    val exportLauncher = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri ->
        if (uri != null) scope.launch {
            val ok = withContext(Dispatchers.IO) { runCatching { ctx.contentResolver.openOutputStream(uri)?.use { it.write(app.store.export().toByteArray()) } }.isSuccess }
            app.toast(if (ok) "Perfis exportados." else "Não foi possível salvar o arquivo.", if (ok) ToastKind.Success else ToastKind.Error)
        }
    }
    val importLauncher = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) scope.launch {
            val text = withContext(Dispatchers.IO) { runCatching { ctx.contentResolver.openInputStream(uri)?.use { it.readBytes().decodeToString() } }.getOrNull() }
            runCatching { app.store.import(text ?: "") }
                .onSuccess { app.toast("$it perfil(is) importado(s).", ToastKind.Success) }
                .onFailure { app.toast(it.message ?: "Arquivo inválido.", ToastKind.Error) }
        }
    }

    val pickPhoto = rememberPhotoPicker(app) { profile.id }
    LazyColumn(Modifier.fillMaxSize().background(Wx.bg).imePadding(), contentPadding = PaddingValues(bottom = 60.dp)) {
        item { SubHeader(app, "Configurações", "SEU WATCHX") }
        item {
            Card(Modifier.padding(horizontal = 20.dp, vertical = 10.dp), padding = 18.dp, shape = RoundedCornerShape(26.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    EditableAvatar(profile.name, Wx.parse(profile.color), profile.photo, 58.dp, pickPhoto)
                    Spacer(Modifier.width(14.dp))
                    Column(Modifier.weight(1f)) {
                        Text(profile.name, style = MaterialTheme.typography.titleLarge)
                        Text("${profile.addons.size} complementos · ${profile.favorites.size} salvos", style = MaterialTheme.typography.bodySmall, color = Wx.muted)
                    }
                    IconBtn("edit", { editName = true }, size = 40.dp, iconSize = 17.dp)
                }
                Spacer(Modifier.height(14.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    PROFILE_COLORS.forEach { c ->
                        val sel = c.equals(profile.color, ignoreCase = true)
                        Box(
                            Modifier.size(32.dp).clip(CircleShape).background(Wx.parse(c)).border(if (sel) 3.dp else 0.dp, Color.White, CircleShape)
                                .pressable({ app.store.setColor(c) }, scaleDown = 0.85f)
                        )
                    }
                    Spacer(Modifier.weight(1f))
                    WxButton("Trocar", { app.navigate(Route.Profiles) }, small = true, style = BtnStyle.Secondary, icon = "users")
                }
            }
        }
        item {
            Section("Reprodução") {
                SwitchRow("next", "Próximo episódio automático", "Ao terminar, busca o próximo na mesma fonte.", s.autoplayNext) { v -> set { it.copy(autoplayNext = v) } }
                Divider()
                Row0("forward", "Pular abertura", when (s.skipIntro) {
                    "auto" -> "Pula sozinho quando o tempo da abertura é conhecido"
                    "off" -> "Botão escondido"
                    else -> "Mostra o botão Pular abertura"
                })
                Row(Modifier.padding(start = 66.dp, end = 16.dp, bottom = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("button" to "Botão", "auto" to "Automático", "off" to "Desligado").forEach { (v, l) ->
                        WxChip(l, s.skipIntro == v, { set { it.copy(skipIntro = v) } })
                    }
                }
                if (s.skipIntro != "off") {
                    Text("Sem tempo conhecido, o botão avança:", color = Wx.muted, fontSize = 12.sp, modifier = Modifier.padding(start = 66.dp, end = 16.dp, bottom = 8.dp))
                    Row(Modifier.padding(start = 66.dp, end = 16.dp, bottom = 14.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf(60, 85, 90, 120).forEach { n -> WxChip(if (n % 60 == 0) "${n / 60}min" else "${n / 60}:${"%02d".format(n % 60)}", s.introSeconds == n, { set { it.copy(introSeconds = n) } }) }
                    }
                }
                Divider()
                Row0("rewind", "Pular ao tocar duas vezes", "${s.skipSeconds} segundos") {}
                Row(Modifier.padding(start = 66.dp, end = 16.dp, bottom = 14.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf(5, 10, 15, 30).forEach { n -> WxChip("${n}s", s.skipSeconds == n, { set { it.copy(skipSeconds = n) } }) }
                }
                Divider()
                Row0("cc", "Idioma da legenda", when (s.subtitleLang) { "" -> "Desligada"; "por" -> "Português"; "eng" -> "Inglês"; "spa" -> "Espanhol"; else -> s.subtitleLang })
                FlowRow(Modifier.padding(start = 66.dp, end = 16.dp, bottom = 14.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("por" to "Português", "eng" to "Inglês", "spa" to "Espanhol", "" to "Desligada").forEach { (c, l) ->
                        WxChip(l, s.subtitleLang == c, { set { it.copy(subtitleLang = c) } })
                    }
                }
                Divider()
                Row0("aspect", "Tamanho da legenda", "${(s.subtitleScale * 100).toInt()}%")
                Row(Modifier.padding(start = 66.dp, end = 16.dp, bottom = 14.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf(0.8f to "P", 1f to "M", 1.25f to "G", 1.5f to "GG").forEach { (v, l) ->
                        WxChip(l, kotlin.math.abs(s.subtitleScale - v) < 0.01f, { set { it.copy(subtitleScale = v) } })
                    }
                }
            }
        }
        item {
            Section("Torrents e servidor") {
                SwitchRow("magnet", "Motor de torrent embutido", "Toca fontes torrent direto no celular, sem servidor.", s.torrentEngine) { v -> set { it.copy(torrentEngine = v) } }
                Divider()
                TextSetting("server", "Servidor de streaming", "Opcional: servidor do Stremio na sua rede", s.streamingServer, "http://192.168.0.10:11470") { v -> set { it.copy(streamingServer = v) } }
            }
        }
        item {
            Section("Salas e chamada") {
                TextSetting("globe", "Servidor das salas", "Padrão público (compatível com o site)", if (s.broker == DEFAULT_BROKER) "" else s.broker, DEFAULT_BROKER) { v ->
                    if (v.isEmpty() || v.startsWith("wss://")) set { it.copy(broker = v.ifEmpty { DEFAULT_BROKER }) } else app.toast("Use um endereço wss://", ToastKind.Error)
                }
                Divider()
                TextSetting("server", "Servidor TURN", "Ajuda a call atravessar redes difíceis", s.turnUrl, "turn:turn.exemplo.com:3478") { v -> set { it.copy(turnUrl = v) } }
                if (s.turnUrl.isNotBlank()) {
                    Divider()
                    TextSetting("user", "Usuário TURN", "Opcional", s.turnUser, "usuário") { v -> set { it.copy(turnUser = v) } }
                    Divider()
                    TextSetting("lock", "Senha TURN", "Opcional", s.turnPassword, "senha", password = true) { v -> set { it.copy(turnPassword = v) } }
                }
            }
        }
        item {
            Section("Conteúdo") {
                Row0("puzzle", "Complementos", "${profile.addons.size} instalados", onClick = { app.navigate(Route.Addons) })
                Divider()
                TextSetting("youtube", "Chave da API do YouTube", "Para buscar vídeos por nome", s.youtubeKey, "AIza…", password = true) { v -> set { it.copy(youtubeKey = v) } }
                Divider()
                Row0("trash", "Limpar histórico", "${profile.history.size} itens", onClick = { app.store.clearHistory(); app.toast("Histórico limpo.") })
            }
        }
        item {
            Section("Backup") {
                Row0("upload", "Exportar perfis", "Arquivo compatível com o WatchX web", onClick = { exportLauncher.launch("watchx-perfis.json") })
                Divider()
                Row0("download", "Importar perfis", "De um arquivo exportado", onClick = { importLauncher.launch(arrayOf("application/json", "text/plain", "*/*")) })
            }
        }
        item {
            Column(Modifier.fillMaxWidth().padding(24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Logo(36.dp)
                Spacer(Modifier.height(6.dp))
                Wordmark(18f)
                Text("Versão ${BuildConfig.VERSION_NAME} · feito para assistir junto", style = MaterialTheme.typography.bodySmall, color = Wx.faint)
            }
        }
    }

    if (editName) {
        var n by remember { mutableStateOf(profile.name) }
        WxSheet("Seu nome", { editName = false }) {
            WxField(n, { n = it.take(30) }, "Como quer ser chamado?", icon = "user", onDone = { app.store.rename(n); app.room.refreshName(); editName = false })
            Spacer(Modifier.height(12.dp))
            WxButton("Salvar", { app.store.rename(n); app.room.refreshName(); editName = false }, icon = "check", modifier = Modifier.fillMaxWidth())
        }
    }
}

private val SUGGESTED = listOf(
    Triple("OpenSubtitles", "Legendas em português para quase tudo.", "https://opensubtitles-v3.strem.io/manifest.json"),
    Triple("Cinemeta", "Catálogo e informações de filmes e séries.", CINEMETA),
)

@Composable
fun AddonsScreen(app: AppState) {
    val data by app.store.data.collectAsState()
    val profile = data.profiles.firstOrNull { it.id == data.activeId } ?: return
    var url by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var details by remember { mutableStateOf<AddonEntry?>(null) }
    val scope = rememberCoroutineScope()
    fun install(u: String) {
        if (u.isBlank() || busy) return
        busy = true
        scope.launch {
            runCatching { app.stremio.install(u) }
                .onSuccess { a -> app.store.addAddon(a); url = ""; app.toast("${a.name} instalado.", ToastKind.Success); app.loadHome(force = true) }
                .onFailure { app.toast(it.message ?: "Não foi possível instalar.", ToastKind.Error) }
            busy = false
        }
    }

    LazyColumn(Modifier.fillMaxSize().background(Wx.bg).imePadding(), contentPadding = PaddingValues(bottom = 60.dp)) {
        item { SubHeader(app, "Complementos", "PLUGINS DO STREMIO") }
        item {
            Column(Modifier.padding(horizontal = 20.dp, vertical = 10.dp)) {
                Text("Cole o link de um complemento compatível com o Stremio. Eles trazem catálogos, fontes e legendas.", style = MaterialTheme.typography.bodyMedium, color = Wx.muted)
                Spacer(Modifier.height(12.dp))
                WxField(url, { url = it }, "https://…/manifest.json ou stremio://…", icon = "link", keyboard = KeyboardType.Uri, onDone = { install(url) })
                Spacer(Modifier.height(10.dp))
                WxButton("Instalar", { install(url) }, icon = "plus", loading = busy, enabled = url.isNotBlank(), modifier = Modifier.fillMaxWidth())
            }
        }
        val missing = SUGGESTED.filter { s -> profile.addons.none { it.url.trimEnd('/') == s.third.trimEnd('/') } }
        if (missing.isNotEmpty()) {
            item { Text("SUGESTÕES", fontSize = 10.5.sp, fontWeight = FontWeight.W800, letterSpacing = 1.5.sp, color = Wx.faint, modifier = Modifier.padding(start = 24.dp, top = 16.dp, bottom = 8.dp)) }
            items(missing, key = { "s" + it.third }) { (n, d, u) ->
                Row(
                    Modifier.padding(horizontal = 20.dp, vertical = 4.dp).fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Wx.panel).border(1.dp, Wx.lineSoft, RoundedCornerShape(20.dp)).padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(Modifier.size(42.dp).clip(RoundedCornerShape(14.dp)).background(Wx.plum), contentAlignment = Alignment.Center) { WxIcon("puzzle", size = 19.dp, tint = Wx.lavender) }
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text(n, style = MaterialTheme.typography.titleSmall)
                        Text(d, style = MaterialTheme.typography.bodySmall, color = Wx.muted)
                    }
                    WxButton("Instalar", { install(u) }, small = true, style = BtnStyle.Secondary)
                }
            }
        }
        item { Text("INSTALADOS · ${profile.addons.size}", fontSize = 10.5.sp, fontWeight = FontWeight.W800, letterSpacing = 1.5.sp, color = Wx.faint, modifier = Modifier.padding(start = 24.dp, top = 20.dp, bottom = 8.dp)) }
        if (profile.addons.isEmpty()) item { EmptyState("puzzle", "Nenhum complemento", "Instale um complemento para ver catálogos e fontes.") }
        items(profile.addons, key = { it.url }) { a ->
            val i = profile.addons.indexOf(a)
            Row(
                Modifier.animateItem().padding(horizontal = 20.dp, vertical = 4.dp).fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Wx.panel)
                    .border(1.dp, Wx.lineSoft, RoundedCornerShape(20.dp)).pressable({ details = a }, scaleDown = 0.99f).padding(14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(46.dp).clip(RoundedCornerShape(14.dp)).background(Wx.surface), contentAlignment = Alignment.Center) {
                    if (a.logo != null) Img(a.logo, Modifier.fillMaxSize(), fallbackIcon = "puzzle") else WxIcon("puzzle", size = 20.dp, tint = Wx.lavender)
                }
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(a.name, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(
                        a.resourceNames.joinToString(" · ") { when (it) { "catalog" -> "catálogo"; "stream" -> "fontes"; "subtitles" -> "legendas"; "meta" -> "detalhes"; else -> it } } +
                            if (a.version.isNotEmpty()) "  ·  v${a.version}" else "",
                        style = MaterialTheme.typography.bodySmall, color = Wx.muted, maxLines = 1,
                    )
                }
                if (i > 0) IconBtn("down", { app.store.moveAddon(a.url, -1) }, size = 34.dp, iconSize = 14.dp, modifier = Modifier.graphicsRotate180())
                Spacer(Modifier.width(4.dp))
                IconBtn("close", { app.store.removeAddon(a.url); app.loadHome(force = true) }, size = 34.dp, iconSize = 14.dp, tint = Wx.danger)
            }
        }
    }

    details?.let { a ->
        WxSheet(a.name, { details = null }) {
            if (a.description.isNotEmpty()) Text(a.description, style = MaterialTheme.typography.bodyMedium, color = Wx.muted)
            Spacer(Modifier.height(12.dp))
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                a.resourceNames.forEach { Tag(it) }
                a.catalogs.take(12).forEach { Tag(it.name.ifBlank { it.id }, Wx.mint) }
            }
            Spacer(Modifier.height(12.dp))
            Text(a.url, style = MaterialTheme.typography.bodySmall, color = Wx.faint, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Spacer(Modifier.height(16.dp))
            WxButton("Remover", { app.store.removeAddon(a.url); details = null; app.loadHome(force = true) }, style = BtnStyle.Danger, icon = "trash", modifier = Modifier.fillMaxWidth())
        }
    }
}

private fun Modifier.graphicsRotate180() = this.graphicsLayer { rotationZ = 180f }
