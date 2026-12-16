package com.russoviller.cryogenic.ui.components

import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardType
import com.russoviller.cryogenic.R

/**
 * Caixa para digitar a memória (em MB) em vez de arrastar a barra.
 * Aceita só números; mostra o limite quando o valor fica fora de [min]..[max].
 */
@Composable
fun CryoRamInputDialog(
    current: Int,
    min: Int,
    max: Int,
    onConfirm: (Int) -> Unit,
    onDismiss: () -> Unit
) {
    var text by remember { mutableStateOf(current.takeIf { it > 0 }?.toString().orEmpty()) }
    val parsed = text.toIntOrNull()
    val valid = parsed != null && parsed in min..max
    SimpleEditDialog(
        title = stringResource(R.string.cryo_ram_type_title),
        value = text,
        onValueChange = { v -> text = v.filter { it.isDigit() }.take(6) },
        label = { Text(text = "MB") },
        isError = text.isNotEmpty() && !valid,
        supportingText = { Text(text = stringResource(R.string.cryo_ram_type_range, min, max)) },
        singleLine = true,
        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
        onDismissRequest = onDismiss,
        onConfirm = {
            if (valid) {
                onConfirm(parsed!!)
                onDismiss()
            }
        }
    )
}
