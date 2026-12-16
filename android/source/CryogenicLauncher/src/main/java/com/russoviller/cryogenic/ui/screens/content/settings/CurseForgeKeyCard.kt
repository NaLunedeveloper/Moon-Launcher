package com.russoviller.cryogenic.ui.screens.content.settings

import android.app.Activity
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.game.download.assets.platform.curseforge.CurseForgeKeyCheck
import com.russoviller.cryogenic.setting.AllSettings
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import com.russoviller.cryogenic.ui.components.CryoTonalButton
import com.russoviller.cryogenic.ui.components.OwnOutlinedTextField
import com.russoviller.cryogenic.ui.components.TitleAndSummary
import com.russoviller.cryogenic.ui.screens.content.settings.layouts.CardPosition
import com.russoviller.cryogenic.ui.screens.content.settings.layouts.SettingsCard
import com.russoviller.cryogenic.utils.network.openLink
import kotlinx.coroutines.launch

/**
 * Chave da API do CurseForge: sem ela o launcher usa um espelho (lento, números de downloads
 * desatualizados e downloads que não contam para o autor).
 */
@Composable
fun CurseForgeKeyCard(position: CardPosition, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val value = AllSettings.curseForgeApiKey.state
    var visible by remember { mutableStateOf(false) }
    var testing by remember { mutableStateOf(false) }
    val status = CurseForgeKeyCheck.state

    SettingsCard(modifier = modifier, position = position) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(all = 16.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            TitleAndSummary(
                title = stringResource(R.string.cryo_cf_key_title),
                summary = stringResource(R.string.cryo_cf_key_summary)
            )
            OwnOutlinedTextField(
                modifier = Modifier.fillMaxWidth(),
                value = value,
                textStyle = MaterialTheme.typography.labelMedium,
                onValueChange = { text ->
                    AllSettings.curseForgeApiKey.save(text.trim())
                    CurseForgeKeyCheck.reset()
                },
                singleLine = true,
                visualTransformation = if (visible) VisualTransformation.None else PasswordVisualTransformation(),
                trailingIcon = {
                    IconButton(onClick = { visible = !visible }) {
                        Icon(
                            painter = painterResource(if (visible) R.drawable.ic_visibility_off_outlined else R.drawable.ic_visibility_outlined),
                            contentDescription = null
                        )
                    }
                },
                shape = MaterialTheme.shapes.large
            )
            val (statusText, statusColor) = when {
                testing -> stringResource(R.string.cryo_cf_key_testing) to CryoGlassColors.Frost
                status == CurseForgeKeyCheck.Status.VALID -> stringResource(R.string.cryo_cf_key_valid) to Color(0xFF7CE38B)
                status == CurseForgeKeyCheck.Status.INVALID -> stringResource(R.string.cryo_cf_key_invalid) to MaterialTheme.colorScheme.error
                status == CurseForgeKeyCheck.Status.NETWORK -> stringResource(R.string.cryo_cf_key_network) to MaterialTheme.colorScheme.error
                value.isBlank() -> stringResource(R.string.cryo_cf_key_missing) to Color(0xFFFFC46B)
                else -> stringResource(R.string.cryo_cf_key_untested) to CryoGlassColors.Frost
            }
            Text(text = statusText, color = statusColor, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                CryoTonalButton(
                    enabled = !testing && value.isNotBlank(),
                    onClick = {
                        testing = true
                        scope.launch {
                            CurseForgeKeyCheck.test(value)
                            testing = false
                        }
                    }
                ) {
                    Icon(painterResource(R.drawable.ic_check), null, modifier = Modifier.size(16.dp))
                    Text(text = stringResource(R.string.cryo_cf_key_test), modifier = Modifier.padding(start = 6.dp))
                }
                CryoTonalButton(onClick = { (context as? Activity)?.openLink("https://console.curseforge.com/") }) {
                    Text(text = stringResource(R.string.cryo_cf_key_get))
                }
            }
        }
    }
}
