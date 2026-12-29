# prj7 —— 专题六：Cache 设计（实践 20 / 21 / 22 / 23）

报告：`prj7_Cache设计专题_实验报告.md` + `prj7_Cache设计专题_实验报告_林岳_2024K8009929018.pdf`（5 页，配 `figures/fig1_cache_hierarchy.svg` 与 `figures/fig2_dcache_fsm_cacop.svg`，与 `exp20` 独立模块及 `exp19→21→22→23` 补丁链一致：含 2 路冷启动 `cache.v`、VIPT 64B 突发 `icache.v`、VIPT 回写+旁路一致性 `dcache.v`、`CACOP` 维护指令与 `33.333 MHz` 时序收敛取舍，另附 `exp24` 结课探索尾注；已署名林岳 / 王煜皓 / 高山巴图）。
素材在 `prj7/exp20~exp23/` 与 `prj7/logs/`。
