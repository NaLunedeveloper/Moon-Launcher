package com.russoviller.cryogenic.setting.enums

import com.russoviller.cryogenic.R

/** Forma da onda que troca a interface ao ligar (sem cutscene) ou desligar o Liquid Glass. */
enum class CryoLiquidWave(val textRes: Int) {
    /** Onda orgânica que sai de onde foi ativado (botão ou toque). */
    RANDOM(R.string.cryo_wave_random),
    TOP_DOWN(R.string.cryo_wave_top_down),
    BOTTOM_UP(R.string.cryo_wave_bottom_up),
    LEFT_RIGHT(R.string.cryo_wave_left_right),
    /** Três ondas nascem em pontos diferentes e se juntam. */
    THREE_POINTS(R.string.cryo_wave_three_points)
}
