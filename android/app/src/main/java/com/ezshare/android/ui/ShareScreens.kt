package com.ezshare.android.ui

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.Article
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Folder
import androidx.compose.material.icons.outlined.KeyboardArrowLeft
import androidx.compose.material.icons.outlined.Sort
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.ezshare.android.server.ShareEntry
import com.ezshare.android.server.ShareManager
import com.ezshare.android.server.UiState

private enum class SortKey(val label: String) {
    NAME("名称"),
    SIZE("大小"),
    TIME("修改时间")
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun FilesScreen(
    state: UiState,
    onPickFiles: () -> Unit,
    onPickFolder: () -> Unit,
    onMkdir: (String) -> Unit,
    onOpen: (ShareEntry) -> Unit,
    onDelete: (ShareEntry) -> Unit,
    onDeleteMany: (List<ShareEntry>) -> Unit,
    onCopyLink: (ShareEntry) -> Unit
) {
    var menuExpanded by remember { mutableStateOf(false) }
    var sortMenu by remember { mutableStateOf(false) }
    var showMkdir by remember { mutableStateOf(false) }
    var folderName by remember { mutableStateOf("") }
    var query by remember { mutableStateOf("") }
    var sortKey by remember { mutableStateOf(SortKey.NAME) }
    var ascending by remember { mutableStateOf(true) }
    var selecting by remember { mutableStateOf(false) }
    var selected by remember { mutableStateOf(setOf<String>()) }
    var pendingDelete by remember { mutableStateOf<List<ShareEntry>?>(null) }

    // 换目录就退出多选，避免选中项残留在其他路径上。
    LaunchedEffect(state.currentPath) {
        selecting = false
        selected = emptySet()
    }

    val matched = if (query.isBlank()) state.fileEntries
        else state.fileEntries.filter { it.name.contains(query.trim(), ignoreCase = true) }

    // 目录永远排在文件前面；同组内按选定键排序。
    val ordered = remember(matched, sortKey, ascending) {
        val base: Comparator<ShareEntry> = when (sortKey) {
            SortKey.NAME -> compareBy { it.name.lowercase() }
            SortKey.SIZE -> compareBy { it.size }
            SortKey.TIME -> compareBy { it.modified }
        }
        val cmp = if (ascending) base else base.reversed()
        matched.filter { it.isDirectory }.sortedWith(cmp) +
            matched.filterNot { it.isDirectory }.sortedWith(cmp)
    }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        floatingActionButton = {
            if (!selecting) {
                Box {
                    FloatingActionButton(
                        onClick = { menuExpanded = true },
                        containerColor = MaterialTheme.colorScheme.primary,
                        contentColor = MaterialTheme.colorScheme.onPrimary,
                        shape = RoundedCornerShape(15.dp)
                    ) {
                        Icon(Icons.Outlined.Add, contentDescription = "添加")
                    }
                    DropdownMenu(expanded = menuExpanded, onDismissRequest = { menuExpanded = false }) {
                        DropdownMenuItem(
                            text = { Text("添加文件") },
                            leadingIcon = { Icon(Icons.Outlined.Add, contentDescription = null) },
                            onClick = { menuExpanded = false; onPickFiles() }
                        )
                        DropdownMenuItem(
                            text = { Text("导入文件夹") },
                            leadingIcon = { Icon(Icons.Outlined.Folder, contentDescription = null) },
                            onClick = { menuExpanded = false; onPickFolder() }
                        )
                        DropdownMenuItem(
                            text = { Text("新建文件夹") },
                            leadingIcon = { Icon(Icons.Outlined.Folder, contentDescription = null) },
                            onClick = { menuExpanded = false; folderName = ""; showMkdir = true }
                        )
                    }
                }
            }
        },
        bottomBar = {
            if (selecting) {
                SelectionBar(
                    // 只统计当前列表里仍存在的选中项，刷新后不留幽灵计数
                    count = ordered.count { it.relativePath in selected },
                    total = ordered.size,
                    canDelete = state.allowDelete,
                    onSelectAll = {
                        selected = if (selected.size == ordered.size) emptySet()
                        else ordered.map { it.relativePath }.toSet()
                    },
                    onCopyLink = {
                        ordered.firstOrNull { it.relativePath in selected }?.let(onCopyLink)
                    },
                    onDelete = {
                        val chosen = ordered.filter { it.relativePath in selected }
                        if (chosen.isNotEmpty()) pendingDelete = chosen
                    }
                )
            }
        }
    ) { padding ->
        LazyColumn(
            Modifier.padding(padding).fillMaxSize(),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(14.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            item {
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                        .background(MaterialTheme.colorScheme.primaryContainer)
                        .padding(horizontal = 4.dp, vertical = 3.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    if (state.currentPath.isNotEmpty()) {
                        IconButton(
                            onClick = { ShareManager.browse("..") },
                            modifier = Modifier.size(36.dp)
                        ) {
                            Icon(Icons.Outlined.KeyboardArrowLeft, contentDescription = "返回上一级",
                                tint = MaterialTheme.colorScheme.onPrimaryContainer,
                                modifier = Modifier.size(20.dp))
                        }
                    } else {
                        Spacer(Modifier.width(8.dp))
                    }
                    Column(Modifier.weight(1f)) {
                        Text(
                            if (state.currentPath.isEmpty()) "共享目录" else state.currentPath,
                            fontWeight = FontWeight.SemiBold,
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onPrimaryContainer,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Text(
                            if (query.isBlank()) "${state.fileEntries.size} 个项目"
                            else "${ordered.size} / ${state.fileEntries.size} 个项目",
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.8f)
                        )
                    }
                    Box {
                        IconButton(onClick = { sortMenu = true }, modifier = Modifier.size(36.dp)) {
                            Icon(Icons.Outlined.Sort, contentDescription = "排序",
                                tint = MaterialTheme.colorScheme.onPrimaryContainer,
                                modifier = Modifier.size(18.dp))
                        }
                        DropdownMenu(expanded = sortMenu, onDismissRequest = { sortMenu = false }) {
                            SortKey.entries.forEach { key ->
                                DropdownMenuItem(
                                    text = {
                                        val arrow = if (ascending) "↑" else "↓"
                                        Text(if (sortKey == key) "${key.label} $arrow" else key.label)
                                    },
                                    onClick = {
                                        if (sortKey == key) ascending = !ascending
                                        else { sortKey = key; ascending = true }
                                        sortMenu = false
                                    }
                                )
                            }
                        }
                    }
                    TextButton(onClick = {
                        if (selecting) { selecting = false; selected = emptySet() } else selecting = true
                    }) {
                        Text(
                            if (selecting) "取消" else "多选",
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onPrimaryContainer
                        )
                    }
                }
            }
            if (state.fileEntries.size > 6) {
                item {
                    EzTextField(
                        value = query,
                        onValueChange = { query = it },
                        label = "筛选当前目录",
                        modifier = Modifier.padding(bottom = 2.dp)
                    )
                }
            }
            if (state.fileEntries.isEmpty()) {
                item { EzEmptyState(Icons.Outlined.Folder, "这里还是空的", "点击右下角添加文件") }
            } else if (ordered.isEmpty()) {
                item { EzEmptyState(Icons.Outlined.Folder, "没有匹配的项目", "换个关键词试试") }
            } else {
                items(ordered, key = { it.relativePath }) { entry ->
                    val press = remember { MutableInteractionSource() }
                    val picked = entry.relativePath in selected
                    Row(
                        Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                            .background(
                                if (selecting && picked) MaterialTheme.colorScheme.primaryContainer
                                else MaterialTheme.colorScheme.surface
                            )
                            .combinedClickable(
                                interactionSource = press,
                                indication = null,
                                onClick = {
                                    if (selecting) {
                                        selected = if (picked) selected - entry.relativePath
                                        else selected + entry.relativePath
                                    } else {
                                        onOpen(entry)
                                    }
                                },
                                onLongClick = {
                                    selecting = true
                                    selected = selected + entry.relativePath
                                }
                            )
                            .pressScale(press)
                            .padding(horizontal = 12.dp, vertical = 9.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Box(
                            Modifier.size(34.dp).clip(RoundedCornerShape(10.dp))
                                .background(
                                    when {
                                        selecting && picked -> MaterialTheme.colorScheme.primary
                                        entry.isDirectory -> MaterialTheme.colorScheme.primaryContainer
                                        else -> MaterialTheme.colorScheme.secondaryContainer
                                    }
                                ),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = when {
                                    selecting && picked -> Icons.Outlined.Check
                                    entry.isDirectory -> Icons.Outlined.Folder
                                    else -> Icons.Outlined.Article
                                },
                                contentDescription = null,
                                tint = when {
                                    selecting && picked -> MaterialTheme.colorScheme.onPrimary
                                    entry.isDirectory -> MaterialTheme.colorScheme.primary
                                    else -> MaterialTheme.colorScheme.secondary
                                },
                                modifier = Modifier.size(18.dp)
                            )
                        }
                        Spacer(Modifier.width(11.dp))
                        Column(Modifier.weight(1f)) {
                            Text(entry.name, style = MaterialTheme.typography.bodyMedium,
                                fontWeight = FontWeight.Medium, maxLines = 1,
                                overflow = TextOverflow.Ellipsis)
                            val subtitle = when {
                                entry.isDirectory -> "文件夹"
                                entry.modifiedLabel.isNotEmpty() -> formatSize(entry.size) + " · " + entry.modifiedLabel.take(16)
                                else -> formatSize(entry.size)
                            }
                            Text(subtitle, style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        if (!selecting && state.allowDelete) {
                            IconButton(onClick = { pendingDelete = listOf(entry) },
                                modifier = Modifier.size(32.dp)) {
                                Icon(Icons.Outlined.Delete, contentDescription = "删除",
                                    tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(17.dp))
                            }
                        }
                    }
                }
            }
        }
    }

    if (showMkdir) {
        AlertDialog(
            onDismissRequest = { showMkdir = false },
            title = { Text("新建文件夹", style = MaterialTheme.typography.titleMedium) },
            text = {
                EzTextField(
                    value = folderName,
                    onValueChange = { folderName = it },
                    label = "文件夹名称"
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    if (folderName.isNotBlank()) onMkdir(folderName.trim())
                    showMkdir = false
                }) { Text("创建") }
            },
            dismissButton = { TextButton(onClick = { showMkdir = false }) { Text("取消") } }
        )
    }

    val doomed = pendingDelete
    if (doomed != null) {
        AlertDialog(
            onDismissRequest = { pendingDelete = null },
            title = {
                Text(
                    if (doomed.size == 1) "删除「${doomed.first().name}」" else "删除 ${doomed.size} 项",
                    style = MaterialTheme.typography.titleMedium
                )
            },
            text = { Text("这些项目会从共享目录中移除，无法撤销。") },
            confirmButton = {
                TextButton(onClick = {
                    pendingDelete = null
                    selecting = false
                    selected = emptySet()
                    if (doomed.size == 1) onDelete(doomed.first()) else onDeleteMany(doomed)
                }) { Text("删除", color = MaterialTheme.colorScheme.error) }
            },
            dismissButton = { TextButton(onClick = { pendingDelete = null }) { Text("取消") } }
        )
    }
}

@Composable
private fun SelectionBar(
    count: Int,
    total: Int,
    canDelete: Boolean,
    onSelectAll: () -> Unit,
    onCopyLink: () -> Unit,
    onDelete: () -> Unit
) {
    Surface(color = MaterialTheme.colorScheme.surface, shadowElevation = 10.dp) {
        Row(
            Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("已选 $count 项", style = MaterialTheme.typography.labelLarge,
                fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.weight(1f))
            TextButton(onClick = onSelectAll) {
                Text(if (count == total && total > 0) "取消全选" else "全选",
                    style = MaterialTheme.typography.labelMedium)
            }
            if (count == 1) {
                TextButton(onClick = onCopyLink) {
                    Icon(Icons.Outlined.ContentCopy, contentDescription = null,
                        modifier = Modifier.size(14.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("链接", style = MaterialTheme.typography.labelMedium)
                }
            }
            if (canDelete) {
                TextButton(onClick = onDelete) {
                    Icon(Icons.Outlined.Delete, contentDescription = null,
                        tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(14.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("删除", style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.error)
                }
            }
        }
    }
}

@Composable
fun TextsScreen(
    state: UiState,
    onSend: (String) -> Unit,
    onCopy: (String) -> Unit,
    onDeleteText: (String) -> Unit
) {
    var draft by remember { mutableStateOf("") }
    LazyColumn(
        Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background),
        contentPadding = androidx.compose.foundation.layout.PaddingValues(14.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item {
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp))
                    .background(MaterialTheme.colorScheme.surface)
                    .padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    BrandMark(size = 22)
                    Spacer(Modifier.width(8.dp))
                    Text("发送文本", style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.SemiBold)
                }
                EzTextField(
                    value = draft,
                    onValueChange = { draft = it },
                    label = "粘贴或输入要共享的文字…",
                    modifier = Modifier.height(92.dp),
                    singleLine = false,
                    minLines = 3,
                    maxLines = 6
                )
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                    EzButton(text = "发送到共享", onClick = {
                        onSend(draft)
                        draft = ""
                    }, compact = true)
                }
            }
        }
        item {
            SectionTitle(text = "共享文本（${state.snippets.size}）")
        }
        if (state.snippets.isEmpty()) {
            item { EzEmptyState(Icons.Outlined.Article, "还没有共享文本", "在上方输入文字并发送") }
        } else {
            items(state.snippets, key = { it.id }) { snippet ->
                Column(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                        .background(MaterialTheme.colorScheme.surface)
                        .padding(horizontal = 13.dp, vertical = 11.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text(
                        snippet.content.replace('\n', ' ').take(200),
                        style = MaterialTheme.typography.bodyMedium
                    )
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            "${snippet.content.length} 字符",
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.weight(1f)
                        )
                        TextButton(onClick = { onCopy(snippet.content) }) {
                            Icon(Icons.Outlined.ContentCopy, contentDescription = null, modifier = Modifier.size(14.dp))
                            Spacer(Modifier.width(4.dp))
                            Text("复制", style = MaterialTheme.typography.labelMedium)
                        }
                        if (state.allowDelete) {
                            TextButton(onClick = { onDeleteText(snippet.id) }) {
                                Icon(Icons.Outlined.Delete, contentDescription = null, modifier = Modifier.size(14.dp))
                                Spacer(Modifier.width(4.dp))
                                Text("删除", style = MaterialTheme.typography.labelMedium)
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun formatSize(bytes: Long): String = when {
    bytes <= 0 -> "0 B"
    bytes < 1024 -> "$bytes B"
    bytes < 1024 * 1024 -> "${bytes / 1024} KB"
    else -> "%.1f MB".format(bytes / 1024.0 / 1024.0)
}
