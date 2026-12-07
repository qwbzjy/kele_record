@file:OptIn(ExperimentalMaterial3Api::class)

package com.cola.record.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Place
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.cola.record.data.MainViewModel
import com.cola.record.data.Place
import com.cola.record.data.toPhotoList
import com.cola.record.data.toPhotoString

val placeCategories = listOf("公园", "商场", "游乐场", "水族馆", "图书馆", "亲子乐园", "农场", "其他")

@Composable
fun PlacesScreen(vm: MainViewModel, onBack: (() -> Unit)? = null) {
    val places by vm.places.collectAsState()
    val syncConfig by vm.syncConfig.collectAsState()
    val readOnly = !syncConfig.isPrimary

    var query by remember { mutableStateOf("") }
    var category by remember { mutableStateOf("全部") }
    var editing by remember { mutableStateOf<Place?>(null) }
    var showSheet by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf<Place?>(null) }

    val filtered = places.filter { place ->
        (category == "全部" || place.category == category) &&
            (query.isBlank() || listOf(
                place.name,
                place.address,
                place.note,
                place.facilities,
                place.ageRange
            ).any { it.contains(query, ignoreCase = true) })
    }

    Box(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background)) {
        LazyColumn(
            Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            item {
                Column {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        if (onBack != null) {
                            IconButton(onClick = onBack) {
                                Icon(Icons.AutoMirrored.Filled.ArrowBack, "返回")
                            }
                            Spacer(Modifier.width(4.dp))
                        }
                        Text(
                            "周边游玩地",
                            style = MaterialTheme.typography.headlineSmall,
                            fontWeight = FontWeight.Bold
                        )
                    }
                    Text(
                        if (places.isEmpty()) "手动录入带宝宝常去或想去的地方，记录时可直接选用"
                        else "共 ${places.size} 个地点，录入外出活动时可一键选用",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
            item {
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    placeholder = { Text("搜索名称、地址、设施") },
                    leadingIcon = { Icon(Icons.Filled.Search, null) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            }
            item {
                Row(
                    Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    (listOf("全部") + placeCategories).forEach { option ->
                        FilterChip(
                            selected = category == option,
                            onClick = { category = option },
                            label = { Text(option) }
                        )
                    }
                }
            }
            if (filtered.isEmpty()) {
                item {
                    EmptyHint(
                        if (places.isEmpty()) "还没有录入游玩地。点右下角按钮添加第一个。"
                        else "没有符合条件的游玩地"
                    )
                }
            }
            items(filtered, key = { it.id }) { place ->
                PlaceCard(
                    place = place,
                    onEdit = {
                        if (readOnly) vm.notifyReadOnly() else {
                            editing = place
                            showSheet = true
                        }
                    },
                    onDelete = {
                        if (readOnly) vm.notifyReadOnly() else deleting = place
                    }
                )
            }
            item { Spacer(Modifier.height(72.dp)) }
        }

        FloatingActionButton(
            onClick = {
                if (readOnly) vm.notifyReadOnly() else {
                    editing = null
                    showSheet = true
                }
            },
            modifier = Modifier.align(Alignment.BottomEnd).padding(20.dp)
        ) {
            Icon(Icons.Filled.Add, "添加游玩地")
        }
    }

    if (showSheet) {
        PlaceSheet(
            existing = editing,
            onDismiss = { showSheet = false },
            onSave = {
                vm.savePlace(it)
                showSheet = false
            },
            onDelete = editing?.let { current ->
                {
                    vm.deletePlace(current)
                    showSheet = false
                }
            }
        )
    }

    deleting?.let { place ->
        ConfirmDialog(
            title = "删除游玩地",
            text = "确定删除「${place.name.ifBlank { "未命名地点" }}」吗？",
            onConfirm = {
                vm.deletePlace(place)
                deleting = null
            },
            onDismiss = { deleting = null }
        )
    }
}

@Composable
private fun PlaceCard(
    place: Place,
    onEdit: () -> Unit,
    onDelete: () -> Unit
) {
    Card(
        Modifier.fillMaxWidth().clickable(onClick = onEdit),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        elevation = CardDefaults.cardElevation(defaultElevation = 1.dp)
    ) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(
                    Icons.Filled.Place,
                    null,
                    tint = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.size(18.dp)
                )
                Spacer(Modifier.width(6.dp))
                Text(
                    place.name.ifBlank { "未命名地点" },
                    style = MaterialTheme.typography.titleSmall,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f)
                )
                if (place.rating > 0) {
                    Text(
                        "★".repeat(place.rating) + "☆".repeat(5 - place.rating),
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.tertiary
                    )
                }
            }
            Row(
                Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                if (place.category.isNotBlank()) Tag(place.category)
                if (place.distance.isNotBlank()) Tag("🚗 ${place.distance}", color = MaterialTheme.colorScheme.surfaceVariant, contentColor = MaterialTheme.colorScheme.onSurfaceVariant)
                if (place.ageRange.isNotBlank()) Tag("👶 ${place.ageRange}", color = MaterialTheme.colorScheme.surfaceVariant, contentColor = MaterialTheme.colorScheme.onSurfaceVariant)
                if (place.fee.isNotBlank()) Tag("💰 ${place.fee}", color = MaterialTheme.colorScheme.surfaceVariant, contentColor = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            if (place.address.isNotBlank()) {
                Text(
                    place.address,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
            }
            val extra = listOf(
                if (place.openHours.isNotBlank()) "开放 ${place.openHours}" else "",
                place.facilities,
                place.note
            ).filter { it.isNotBlank() }.joinToString(" · ")
            if (extra.isNotBlank()) {
                Text(
                    extra,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
            }
            if (place.photos.isNotBlank()) {
                PhotoThumbs(place.photos.toPhotoList(), 44.dp)
            }
            Row(horizontalArrangement = Arrangement.End, modifier = Modifier.fillMaxWidth()) {
                IconButton(onClick = onEdit, modifier = Modifier.size(32.dp)) {
                    Icon(Icons.Filled.Edit, "编辑", modifier = Modifier.size(16.dp))
                }
                IconButton(onClick = onDelete, modifier = Modifier.size(32.dp)) {
                    Icon(
                        Icons.Filled.Delete,
                        "删除",
                        tint = MaterialTheme.colorScheme.error,
                        modifier = Modifier.size(16.dp)
                    )
                }
            }
        }
    }
}

@Composable
private fun PlaceSheet(
    existing: Place?,
    onDismiss: () -> Unit,
    onSave: (Place) -> Unit,
    onDelete: (() -> Unit)? = null
) {
    var name by remember { mutableStateOf(existing?.name ?: "") }
    var category by remember { mutableStateOf(existing?.category ?: "") }
    var address by remember { mutableStateOf(existing?.address ?: "") }
    var distance by remember { mutableStateOf(existing?.distance ?: "") }
    var ageRange by remember { mutableStateOf(existing?.ageRange ?: "") }
    var fee by remember { mutableStateOf(existing?.fee ?: "") }
    var openHours by remember { mutableStateOf(existing?.openHours ?: "") }
    var facilities by remember { mutableStateOf(existing?.facilities ?: "") }
    var rating by remember { mutableStateOf(existing?.rating ?: 0) }
    var photos by remember { mutableStateOf((existing?.photos ?: "").toPhotoList()) }
    var note by remember { mutableStateOf(existing?.note ?: "") }
    var error by remember { mutableStateOf("") }

    FormSheet(
        title = if (existing == null) "📍 添加游玩地" else "📍 编辑游玩地",
        onDismiss = onDismiss,
        onDelete = onDelete,
        onSave = {
            if (name.isBlank()) {
                error = "请先填写地点名称"
            } else {
                onSave(
                    (existing ?: Place()).copy(
                        name = name.trim(),
                        category = category,
                        address = address.trim(),
                        distance = distance.trim(),
                        ageRange = ageRange.trim(),
                        fee = fee.trim(),
                        openHours = openHours.trim(),
                        facilities = facilities.trim(),
                        rating = rating,
                        note = note,
                        photos = photos.toPhotoString()
                    )
                )
            }
        }
    ) {
        TextFieldRow("地点名称", name, { name = it }, placeholder = "如：XX 公园、XX 亲子乐园")
        ChoiceChips("地点类型", placeCategories, category) { category = it }
        ScoreRow("推荐指数", rating, listOf("1", "2", "3", "4", "5")) { rating = it }
        TextFieldRow("地址 / 大致位置", address, { address = it }, placeholder = "如：XX 区 XX 路，XX 地铁站旁")
        TextFieldRow("距离 / 车程", distance, { distance = it }, placeholder = "如：3 公里、开车 20 分钟")
        TextFieldRow("适合年龄", ageRange, { ageRange = it }, placeholder = "如：2-6 岁")
        TextFieldRow("门票 / 消费", fee, { fee = it }, placeholder = "如：免费、成人 60 元")
        TextFieldRow("开放时间", openHours, { openHours = it }, placeholder = "如：9:00-17:00，周一闭馆")
        TextFieldRow(
            "设施",
            facilities,
            { facilities = it },
            placeholder = "如：母婴室、停车场、餐厅、沙池（逗号分隔）"
        )
        Text("照片", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        PhotoEditor(photos, { photos = it })
        TextFieldRow(
            "备注",
            note,
            { note = it },
            minLines = 2,
            placeholder = "如：滑梯很适合宝宝、周末人多、停车方便"
        )
        if (error.isNotBlank()) {
            Text(error, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error)
        }
    }
}