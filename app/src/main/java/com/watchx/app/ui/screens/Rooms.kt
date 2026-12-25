package com.watchx.app.ui.screens

import android.Manifest
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import com.watchx.app.core.ChatMessage
import com.watchx.app.core.PROFILE_COLORS
import com.watchx.app.room.RoomState
import com.watchx.app.ui.AppState
import com.watchx.app.ui.Avatar
import com.watchx.app.ui.BtnStyle
import com.watchx.app.ui.Card
import com.watchx.app.ui.EmptyState
import com.watchx.app.ui.Eyebrow
import com.watchx.app.ui.IconBtn
import com.watchx.app.ui.Img
import com.watchx.app.ui.LiveDot
import com.watchx.app.ui.Route
import com.watchx.app.ui.Tab
import com.watchx.app.ui.ToastKind
import com.watchx.app.ui.WxButton
import com.watchx.app.ui.WxField
import com.watchx.app.ui.WxIcon
import com.watchx.app.ui.WxSheet
import com.watchx.app.ui.pressable
import com.watchx.app.ui.theme.Wx
import kotlin.math.absoluteValue

fun colorFor(id: String): Color = Wx.parse(PROFILE_COLORS[(id.hashCode().absoluteValue) % PROFILE_COLORS.size])

fun shareInvite(ctx: Context, s: RoomState) {
    val text = "Vem assistir comigo no WatchX! 🍿\nSala: ${s.name}\n${s.webLink}\n\nNo app: ${s.appLink}"
    val i = Intent(Intent.ACTION_SEND).apply { type = "text/plain"; putExtra(Intent.EXTRA_TEXT, text) }
    ctx.startActivity(Intent.createChooser(i, "Convidar para a sala").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
}

fun copyText(ctx: Context, label: String, text: String) {
    (ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(ClipData.newPlainText(label, text))
}

/** Joins the voice call, asking for the microphone first. */
@Composable
fun rememberJoinCall(app: AppState): () -> Unit {
    val ctx = LocalContext.current
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { ok ->
        if (ok) app.call.join() else app.toast("Sem o microfone você ainda ouve a turma, mas não fala.", ToastKind.Error)
    }
    return {
        if (ContextCompat.checkSelfPermission(ctx, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) app.call.join()
        else launcher.launch(Manifest.permission.RECORD_AUDIO)
    }
}

@Composable
fun RoomsScreen(app: AppState) {
    val room by app.roomState.collectAsState()
    AnimatedContent(room.active, transitionSpec = { fadeIn(tween(320)) togetherWith fadeOut(tween(200)) }, label = "room") { active ->
        if (active) RoomLive(app) else RoomLanding(app)
    }
}

@Composable
private fun RoomLanding(app: AppState) {
    val data by app.store.data.collectAsState()
    val profile = data.profiles.firstOrNull { it.id == data.activeId } ?: return
    val player by app.player.ui.collectAsState()
    val ctx = LocalContext.current
    var name by rememberSaveable { mutableStateOf("") }
    var code by rememberSaveable { mutableStateOf(app.pendingInvite ?: "") }
    var bringCurrent by remember { mutableStateOf(true) }
    LaunchedEffect(app.pendingInvite) { app.pendingInvite?.let { code = it } }

    LazyColumn(Modifier.fillMaxSize().imePadding(), contentPadding = PaddingValues(bottom = 150.dp)) {
        item { TopBar(app) }
        item { ScreenTitle("SALAS", "Assistam juntos", "Crie uma sala, mande o convite e assistam sincronizados com chamada de voz.") }
        item { Box(Modifier.fillMaxWidth().padding(horizontal = 40.dp, vertical = 6.dp)) { Orbit() } }
        item {
            Card(Modifier.padding(horizontal = 20.dp), padding = 20.dp, bg = Wx.cream, border = Color.Transparent, shape = RoundedCornerShape(28.dp)) {
                Text("NOVA SALA", fontSize = 10.sp, fontWeight = FontWeight.W800, letterSpacing = 1.6.sp, color = Color(0xFF7A6F86))
                Spacer(Modifier.height(6.dp))
                Text("Você comanda o play.", style = MaterialTheme.typography.headlineMedium, color = Wx.onPrimary)
                Spacer(Modifier.height(4.dp))
                Text("Todo mundo vê a mesma cena no mesmo segundo.", style = MaterialTheme.typography.bodyMedium, color = Color(0xFF5E5568))
                Spacer(Modifier.height(14.dp))
                androidx.compose.material3.OutlinedTextField(
                    value = name, onValueChange = { name = it.take(80) }, singleLine = true,
                    placeholder = { Text("Sala de ${profile.name}", color = Color(0xFF8E8496)) },
                    shape = RoundedCornerShape(16.dp), modifier = Modifier.fillMaxWidth(),
                    textStyle = MaterialTheme.typography.bodyLarge.copy(color = Wx.onPrimary),
                    colors = androidx.compose.material3.OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = Wx.primary, unfocusedBorderColor = Color(0x33170E29),
                        focusedContainerColor = Color(0x0D170E29), unfocusedContainerColor = Color(0x0D170E29), cursorColor = Wx.primary,
                    ),
                )
                val cur = player.selection
                if (cur != null) {
                    Spacer(Modifier.height(10.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("Levar “${cur.media.name}”", style = MaterialTheme.typography.bodyMedium, color = Wx.onPrimary, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Switch(bringCurrent, { bringCurrent = it }, colors = SwitchDefaults.colors(checkedTrackColor = Wx.primary, checkedThumbColor = Color.White))
                    }
                }
                Spacer(Modifier.height(14.dp))
                WxButton("Criar sala", { app.createRoom(name, bringCurrent) }, icon = "plus", modifier = Modifier.fillMaxWidth())
            }
        }
        item {
            Card(Modifier.padding(horizontal = 20.dp, vertical = 14.dp), padding = 20.dp, shape = RoundedCornerShape(28.dp)) {
                Eyebrow("TEM UM CONVITE?")
                Spacer(Modifier.height(6.dp))
                Text("Entrar em uma sala", style = MaterialTheme.typography.headlineSmall)
                Spacer(Modifier.height(14.dp))
                WxField(
                    code, { code = it }, "Cole o link ou código do convite", icon = "link", imeAction = ImeAction.Go,
                    onDone = { if (code.isNotBlank()) app.joinRoom(code) },
                    trailing = {
                        IconBtn("copy", {
                            val cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                            cm.primaryClip?.getItemAt(0)?.coerceToText(ctx)?.toString()?.let { code = it.trim() }
                        }, size = 36.dp, iconSize = 15.dp, bg = Wx.surface)
                    },
                )
                Spacer(Modifier.height(12.dp))
                WxButton("Entrar", { if (code.isNotBlank()) app.joinRoom(code) else app.toast("Cole o convite primeiro.", ToastKind.Error) }, icon = "arrow", style = BtnStyle.Secondary, modifier = Modifier.fillMaxWidth(), enabled = code.isNotBlank())
            }
        }
        val last = profile.lastInvite
        if (last != null) item {
            Row(
                Modifier.padding(horizontal = 20.dp).fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Wx.surface)
                    .border(1.dp, Wx.lineSoft, RoundedCornerShape(22.dp)).pressable({ app.joinRoom(last) }, scaleDown = 0.98f).padding(16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(42.dp).clip(RoundedCornerShape(14.dp)).background(Wx.plum), contentAlignment = Alignment.Center) { WxIcon("replay", size = 19.dp, tint = Wx.lavender) }
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text("Voltar para a última sala", style = MaterialTheme.typography.titleSmall)
                    Text(profile.lastRoomName ?: "Sala anterior", style = MaterialTheme.typography.bodySmall, color = Wx.muted, maxLines = 1)
                }
                WxIcon("arrow", size = 18.dp, tint = Wx.muted)
            }
        }
        item {
            Column(Modifier.padding(horizontal = 24.dp, vertical = 22.dp)) {
                listOf(
                    "spark" to "Sincronia fina: o player ajusta a velocidade em milissegundos para ninguém ficar para trás.",
                    "mic" to "Chamada de voz com cancelamento de eco. Use fone para a melhor experiência.",
                    "lock" to "Tudo criptografado de ponta a ponta. Funciona com quem estiver no site do WatchX.",
                ).forEach { (ic, t) ->
                    Row(Modifier.padding(vertical = 7.dp), verticalAlignment = Alignment.Top) {
                        WxIcon(ic, size = 17.dp, tint = Wx.lavender)
                        Spacer(Modifier.width(12.dp))
                        Text(t, style = MaterialTheme.typography.bodyMedium, color = Wx.muted)
                    }
                }
            }
        }
    }
}

@Composable
private fun RoomLive(app: AppState) {
    val room by app.roomState.collectAsState()
    val ctx = LocalContext.current
    var leaveAsk by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize().imePadding()) {
        TopBar(app)
        Column(Modifier.padding(horizontal = 20.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        LiveDot(if (room.connected) Wx.mint else Wx.gold)
                        Spacer(Modifier.width(8.dp))
                        Text(
                            (if (room.isHost) "VOCÊ É O ANFITRIÃO" else "SALA ${room.shortId}") + "  ·  " + room.status.uppercase(),
                            fontSize = 10.sp, fontWeight = FontWeight.W800, letterSpacing = 1.2.sp, color = Wx.muted, maxLines = 1,
                        )
                    }
                    Spacer(Modifier.height(4.dp))
                    Text(room.name, style = MaterialTheme.typography.headlineMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                IconBtn("logout", { leaveAsk = true }, size = 42.dp, iconSize = 18.dp, tint = Wx.danger, bg = Color(0x1AF19AA8), border = Color(0x33F19AA8))
            }
            Spacer(Modifier.height(12.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                WxButton("Convidar", { shareInvite(ctx, room) }, icon = "share", small = true, modifier = Modifier.weight(1f))
                WxButton("Copiar código", { copyText(ctx, "Convite WatchX", room.invite); app.toast("Código copiado.", ToastKind.Success) }, icon = "copy", small = true, style = BtnStyle.Secondary, modifier = Modifier.weight(1f))
            }
            if (!room.isHost && !room.hostOnline && room.connected) {
                Spacer(Modifier.height(10.dp))
                Card(padding = 12.dp, bg = Color(0x1AE9CC91), border = Color(0x33E9CC91)) {
                    Text("O anfitrião está offline. A sala continua assim que ele voltar.", style = MaterialTheme.typography.bodySmall, color = Wx.gold)
                }
            }
            Spacer(Modifier.height(12.dp))
            NowPlayingCard(app, room)
            Spacer(Modifier.height(12.dp))
        }
        RoomPanel(app, Modifier.weight(1f).padding(bottom = 96.dp))
    }
    if (leaveAsk) {
        WxSheet("Sair da sala?", { leaveAsk = false }) {
            Text(
                if (room.isHost) "Você é o anfitrião. A sala fica salva e você pode reabrir depois com o mesmo convite." else "Você pode voltar com o mesmo convite quando quiser.",
                style = MaterialTheme.typography.bodyMedium, color = Wx.muted,
            )
            Spacer(Modifier.height(18.dp))
            WxButton("Sair da sala", { leaveAsk = false; app.leaveRoom() }, icon = "logout", style = BtnStyle.Danger, modifier = Modifier.fillMaxWidth())
            Spacer(Modifier.height(10.dp))
            WxButton("Ficar", { leaveAsk = false }, style = BtnStyle.Ghost, modifier = Modifier.fillMaxWidth())
        }
    }
}

@Composable
private fun NowPlayingCard(app: AppState, room: RoomState) {
    val sel = room.selection
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp))
            .background(Brush.horizontalGradient(listOf(Color(0xFF2A2039), Color(0xFF1A1622))))
            .border(1.dp, Wx.line, RoundedCornerShape(22.dp))
            .pressable({ if (sel != null) app.navigate(Route.Player) else app.goTab(Tab.Explore) }, scaleDown = 0.98f)
            .padding(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.width(92.dp).aspectRatio(16f / 9f).clip(RoundedCornerShape(14.dp)).background(Wx.surface)) {
            if (sel != null) Img(if (sel.media.isYoutube) listOf(sel.media.art.ifEmpty { "https://i.ytimg.com/vi/${sel.media.id}/hqdefault.jpg" }) else sel.media.artUrls, Modifier.fillMaxSize())
            else Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) { WxIcon("film", size = 22.dp, tint = Wx.faint) }
        }
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(if (sel == null) "NADA TOCANDO" else if (room.playing) "TOCANDO AGORA" else "PAUSADO", fontSize = 9.5.sp, fontWeight = FontWeight.W800, letterSpacing = 1.3.sp, color = if (room.playing) Wx.mint else Wx.lavender)
            Spacer(Modifier.height(3.dp))
            Text(
                sel?.media?.name ?: if (room.isHost) "Escolha algo para a turma" else "Aguardando o anfitrião escolher",
                style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            if (sel != null) Text(listOfNotNull(episodeLabel(sel.videoId), fmtTime(room.position)).joinToString("  ·  "), style = MaterialTheme.typography.bodySmall, color = Wx.muted)
        }
        Spacer(Modifier.width(8.dp))
        if (sel != null) IconBtn("expand", { app.navigate(Route.Player) }, size = 40.dp, iconSize = 17.dp, bg = Wx.primary, tint = Wx.onPrimary, border = Color.Transparent)
        else IconBtn("search", { app.goTab(Tab.Explore) }, size = 40.dp, iconSize = 17.dp)
    }
}

/** Call bar + Chat / Fila / Votação / Pessoas. Shared with the player. */
@Composable
fun RoomPanel(app: AppState, modifier: Modifier = Modifier, dense: Boolean = false) {
    val room by app.roomState.collectAsState()
    var tab by rememberSaveable { mutableIntStateOf(0) }
    Column(modifier) {
        CallBar(app, room, Modifier.padding(horizontal = if (dense) 12.dp else 20.dp))
        Spacer(Modifier.height(10.dp))
        Row(
            Modifier.padding(horizontal = if (dense) 12.dp else 20.dp).fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Wx.panel).border(1.dp, Wx.lineSoft, RoundedCornerShape(18.dp)).padding(4.dp),
        ) {
            val unread = room.chat.size
            listOf(
                Triple("chat", "Chat", 0), Triple("queue", "Fila" + if (room.queue.isNotEmpty()) " ${room.queue.size}" else "", 1),
                Triple("vote", "Votação", 2), Triple("users", "${room.peers.size + 1}", 3),
            ).forEach { (ic, label, i) ->
                val sel = tab == i
                val bg by animateColorAsState(if (sel) Wx.raised else Color.Transparent, tween(200), label = "tb")
                Row(
                    Modifier.weight(if (i == 3) 0.7f else 1f).clip(RoundedCornerShape(14.dp)).background(bg).pressable({ tab = i }, scaleDown = 0.96f).padding(vertical = 9.dp),
                    horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
                ) {
                    WxIcon(ic, size = 15.dp, tint = if (sel) Wx.lavender else Wx.muted)
                    Spacer(Modifier.width(5.dp))
                    Text(label, fontSize = 12.sp, fontWeight = FontWeight.W700, color = if (sel) Wx.text else Wx.muted, maxLines = 1)
                }
                if (unread < 0) Unit
            }
        }
        Spacer(Modifier.height(8.dp))
        AnimatedContent(tab, transitionSpec = { fadeIn(tween(220)) togetherWith fadeOut(tween(120)) }, label = "rp", modifier = Modifier.weight(1f)) { t ->
            when (t) {
                0 -> ChatPane(app, room, dense)
                1 -> QueuePane(app, room, dense)
                2 -> PollPane(app, room, dense)
                else -> PeoplePane(app, room, dense)
            }
        }
    }
}

@Composable
private fun CallBar(app: AppState, room: RoomState, modifier: Modifier = Modifier) {
    val call by app.call.state.collectAsState()
    val join = rememberJoinCall(app)
    val inCall = room.peers.filter { it.inCall }
    Row(
        modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(if (call.joined) Color(0xFF1C2A26) else Wx.panel)
            .border(1.dp, if (call.joined) Color(0x448DDCC4) else Wx.lineSoft, RoundedCornerShape(22.dp)).padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically) {
            if (inCall.isEmpty() && !call.joined) {
                WxIcon("phone", size = 17.dp, tint = Wx.muted)
                Spacer(Modifier.width(8.dp))
                Text("Ninguém na call ainda", style = MaterialTheme.typography.bodyMedium, color = Wx.muted, maxLines = 1)
            } else {
                Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy((-6).dp)) {
                    if (call.joined) Avatar(app.profile?.name ?: "Eu", Wx.parse(app.profile?.color ?: "#C2B4FF"), 32.dp, speaking = call.selfSpeaking && !call.muted, photo = app.profile?.photo)
                    inCall.forEach { p -> Avatar(p.name, colorFor(p.id), 32.dp, speaking = p.id in call.speaking) }
                }
                Spacer(Modifier.width(8.dp))
                Text("${inCall.size + if (call.joined) 1 else 0} na call", style = MaterialTheme.typography.labelMedium, color = Wx.mint, maxLines = 1)
            }
        }
        if (call.joined) {
            IconBtn(if (call.muted) "micoff" else "mic", { app.call.toggleMute() }, size = 38.dp, iconSize = 17.dp, bg = if (call.muted) Color(0x33F19AA8) else Wx.raised, tint = if (call.muted) Wx.danger else Wx.text)
            Spacer(Modifier.width(6.dp))
            IconBtn(if (call.deafened) "headoff" else "headphones", { app.call.toggleDeafen() }, size = 38.dp, iconSize = 17.dp, bg = if (call.deafened) Color(0x33F19AA8) else Wx.raised, tint = if (call.deafened) Wx.danger else Wx.text)
            Spacer(Modifier.width(6.dp))
            IconBtn("phoneoff", { app.call.leave() }, size = 38.dp, iconSize = 17.dp, bg = Wx.danger, tint = Color(0xFF2A0F14), border = Color.Transparent)
        } else {
            WxButton("Entrar na call", join, icon = "phone", small = true)
        }
    }
}

@Composable
private fun ChatPane(app: AppState, room: RoomState, dense: Boolean) {
    var text by rememberSaveable { mutableStateOf("") }
    val list = rememberLazyListState()
    val msgs = room.chat
    LaunchedEffect(msgs.size) { if (msgs.isNotEmpty()) list.animateScrollToItem(msgs.size - 1) }
    Column(Modifier.fillMaxSize()) {
        if (msgs.isEmpty()) {
            Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                Text("Diga oi para a turma ✦", style = MaterialTheme.typography.bodyMedium, color = Wx.faint)
            }
        } else {
            LazyColumn(Modifier.weight(1f).fillMaxWidth(), state = list, contentPadding = PaddingValues(horizontal = if (dense) 12.dp else 20.dp, vertical = 6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                items(msgs.size, key = { msgs[it].id }) { i ->
                    val m = msgs[i]
                    val prev = msgs.getOrNull(i - 1)
                    ChatBubble(m, mine = m.sender == room.ownId, showName = prev == null || prev.sender != m.sender || prev.system, modifier = Modifier.animateItem())
                }
            }
        }
        Row(Modifier.padding(horizontal = if (dense) 12.dp else 20.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) {
                WxField(text, { text = it.take(500) }, "Mensagem…", imeAction = ImeAction.Send, onDone = { if (text.isNotBlank()) { app.room.sendChat(text); text = "" } })
            }
            Spacer(Modifier.width(8.dp))
            IconBtn("send", { if (text.isNotBlank()) { app.room.sendChat(text); text = "" } }, size = 50.dp, bg = Wx.primary, tint = Wx.onPrimary, border = Color.Transparent)
        }
    }
}

@Composable
private fun ChatBubble(m: ChatMessage, mine: Boolean, showName: Boolean, modifier: Modifier = Modifier) {
    if (m.system) {
        Text(m.text, style = MaterialTheme.typography.bodySmall, color = Wx.faint, textAlign = TextAlign.Center, modifier = modifier.fillMaxWidth().padding(vertical = 4.dp))
        return
    }
    val c = colorFor(m.sender)
    Column(modifier.fillMaxWidth(), horizontalAlignment = if (mine) Alignment.End else Alignment.Start) {
        if (showName && !mine) Text(m.name, fontSize = 11.sp, fontWeight = FontWeight.W800, color = c, modifier = Modifier.padding(start = 6.dp, bottom = 2.dp, top = 4.dp))
        Box(
            Modifier.widthIn(max = 290.dp)
                .clip(RoundedCornerShape(topStart = 18.dp, topEnd = 18.dp, bottomStart = if (mine) 18.dp else 6.dp, bottomEnd = if (mine) 6.dp else 18.dp))
                .background(if (mine) Wx.primary else Wx.surface)
                .padding(horizontal = 13.dp, vertical = 9.dp)
        ) {
            Text(m.text, style = MaterialTheme.typography.bodyMedium, color = if (mine) Wx.onPrimary else Wx.text)
        }
    }
}

@Composable
private fun QueuePane(app: AppState, room: RoomState, dense: Boolean) {
    val pad = if (dense) 12.dp else 20.dp
    if (room.queue.isEmpty()) {
        EmptyState(
            "queue", "Fila vazia", if (room.isHost) "Quando alguém sugerir algo, aparece aqui para você tocar." else "Escolha um título e toque em Sugerir. O anfitrião decide o que toca.",
            action = { WxButton("Procurar títulos", { app.goTab(Tab.Explore) }, icon = "search", style = BtnStyle.Secondary, small = true) },
        )
        return
    }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(horizontal = pad, vertical = 6.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        items(room.queue.size, key = { "q$it" + room.queue[it].key }) { i ->
            val s = room.queue[i]
            Row(
                Modifier.fillMaxWidth().animateItem().clip(RoundedCornerShape(18.dp)).background(Wx.surface).padding(10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Img(s.media.posterUrls, Modifier.width(44.dp).aspectRatio(2f / 3f).clip(RoundedCornerShape(10.dp)))
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(s.media.name, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(listOfNotNull(episodeLabel(s.videoId), s.stream.quality.ifEmpty { null }, s.media.typeLabel).joinToString("  ·  "), style = MaterialTheme.typography.bodySmall, color = Wx.muted)
                }
                if (room.isHost) {
                    IconBtn("play", { app.room.choose(s, app.resumeFor(s)); app.room.removeSuggestion(i); app.navigate(Route.Player) }, size = 38.dp, iconSize = 15.dp, bg = Wx.primary, tint = Wx.onPrimary, border = Color.Transparent)
                    Spacer(Modifier.width(6.dp))
                    IconBtn("close", { app.room.removeSuggestion(i) }, size = 38.dp, iconSize = 15.dp)
                }
            }
        }
    }
}

@Composable
private fun PollPane(app: AppState, room: RoomState, dense: Boolean) {
    val pad = if (dense) 12.dp else 20.dp
    val poll = room.poll
    var creating by remember { mutableStateOf(false) }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(horizontal = pad, vertical = 6.dp)) {
        if (poll == null) item {
            EmptyState("vote", "Nenhuma votação", if (room.isHost) "Deixe a turma decidir o próximo play." else "O anfitrião pode abrir uma votação.",
                action = if (room.isHost) ({ WxButton("Criar votação", { creating = true }, icon = "plus", small = true) }) else null)
        } else item {
            val total = poll.votes.values.count { it != null }.coerceAtLeast(0)
            val mine = poll.votes[room.ownId]
            Card(padding = 16.dp) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Eyebrow(if (poll.closed) "VOTAÇÃO ENCERRADA" else "VOTAÇÃO ABERTA", color = if (poll.closed) Wx.muted else Wx.mint)
                    Spacer(Modifier.weight(1f))
                    Text("$total voto${if (total == 1) "" else "s"}", style = MaterialTheme.typography.bodySmall, color = Wx.muted)
                }
                Spacer(Modifier.height(6.dp))
                Text(poll.question, style = MaterialTheme.typography.titleLarge)
                Spacer(Modifier.height(12.dp))
                val counts = poll.options.associateWith { o -> poll.votes.values.count { it == o } }
                val winner = counts.maxByOrNull { it.value }?.takeIf { it.value > 0 }?.key
                poll.options.forEach { o ->
                    val n = counts[o] ?: 0
                    val frac by animateFloatAsState(if (total > 0) n / total.toFloat() else 0f, spring(dampingRatio = 0.8f, stiffness = 120f), label = "v")
                    val chosen = mine == o
                    Box(
                        Modifier.padding(vertical = 4.dp).fillMaxWidth().height(48.dp).clip(RoundedCornerShape(14.dp)).background(Wx.surface)
                            .border(1.dp, if (chosen) Wx.lavender else Color.Transparent, RoundedCornerShape(14.dp))
                            .pressable({ if (!poll.closed) app.room.vote(o) }, enabled = !poll.closed, scaleDown = 0.98f)
                    ) {
                        Box(Modifier.fillMaxHeight().fillMaxWidth(frac).background(if (poll.closed && o == winner) Color(0x558DDCC4) else Color(0x409C74FF)))
                        Row(Modifier.fillMaxSize().padding(horizontal = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                            if (chosen) { WxIcon("check", size = 15.dp, tint = Wx.lavender); Spacer(Modifier.width(8.dp)) }
                            Text(o, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text("$n", style = MaterialTheme.typography.labelLarge, color = Wx.muted)
                        }
                    }
                }
                if (room.isHost) {
                    Spacer(Modifier.height(10.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        if (!poll.closed) WxButton("Encerrar", { app.room.closePoll() }, style = BtnStyle.Secondary, small = true, icon = "check")
                        WxButton("Nova votação", { creating = true }, style = BtnStyle.Ghost, small = true, icon = "plus")
                    }
                }
            }
        }
    }
    if (creating) {
        val q = remember { mutableStateOf("O que vamos assistir?") }
        val opts = remember { mutableStateListOf<String>().apply { addAll(room.queue.map { it.media.name }.distinct().take(5).ifEmpty { listOf("", "") }) } }
        WxSheet("Nova votação", { creating = false }) {
            WxField(q.value, { q.value = it.take(120) }, "Pergunta", icon = "vote")
            Spacer(Modifier.height(10.dp))
            opts.forEachIndexed { i, o ->
                WxField(o, { opts[i] = it.take(80) }, "Opção ${i + 1}", modifier = Modifier.padding(vertical = 4.dp),
                    trailing = if (opts.size > 2) ({ IconBtn("close", { opts.removeAt(i) }, size = 32.dp, iconSize = 13.dp, bg = Wx.surface) }) else null)
            }
            if (opts.size < 6) WxButton("Adicionar opção", { opts.add("") }, style = BtnStyle.Ghost, small = true, icon = "plus")
            Spacer(Modifier.height(12.dp))
            WxButton("Abrir votação", {
                val clean = opts.map { it.trim() }.filter { it.isNotEmpty() }.distinct()
                if (clean.size < 2) app.toast("Coloque pelo menos duas opções.", ToastKind.Error)
                else { app.room.createPoll(q.value.trim().ifEmpty { "O que vamos assistir?" }, clean); creating = false }
            }, icon = "vote", modifier = Modifier.fillMaxWidth())
        }
    }
}

@Composable
private fun PeoplePane(app: AppState, room: RoomState, dense: Boolean) {
    val pad = if (dense) 12.dp else 20.dp
    val call by app.call.state.collectAsState()
    val me = app.profile
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(horizontal = pad, vertical = 6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        item {
            PersonRow(me?.name ?: "Você", Wx.parse(me?.color ?: "#C2B4FF"), "Você", room.isHost, call.joined, call.muted, call.selfSpeaking && call.joined && !call.muted, photo = me?.photo)
        }
        items(room.peers, key = { it.id }) { p ->
            PersonRow(
                p.name, colorFor(p.id), if (p.id == room.hostId) "Anfitrião" else "Convidado", p.id == room.hostId, p.inCall, p.muted, p.id in call.speaking,
                Modifier.animateItem(),
            )
        }
    }
}

@Composable
private fun PersonRow(name: String, color: Color, role: String, host: Boolean, inCall: Boolean, muted: Boolean, speaking: Boolean, modifier: Modifier = Modifier, photo: String? = null) {
    Row(modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Wx.surface).padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
        Avatar(name, color, 40.dp, speaking = speaking, photo = photo)
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(name, style = MaterialTheme.typography.titleSmall, maxLines = 1)
                if (host) { Spacer(Modifier.width(6.dp)); WxIcon("crown", size = 14.dp, tint = Wx.gold) }
            }
            Text(role, style = MaterialTheme.typography.bodySmall, color = Wx.muted)
        }
        AnimatedVisibility(inCall, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            WxIcon(if (muted) "micoff" else "mic", size = 17.dp, tint = if (muted) Wx.danger else Wx.mint)
        }
    }
}

@Suppress("unused")
private fun ColumnScope.unused() = Unit
