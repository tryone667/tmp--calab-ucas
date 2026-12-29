# prj6 —— 专题五：TLB MMU 设计（实践 17 / 18 / 19）

报告：`prj6_TLB_MMU设计专题_实验报告.md` + `prj6_TLB_MMU设计专题_实验报告_林岳_2024K8009929018.pdf`（3 页，配 `figures/fig1_mmu_tlb_datapath.svg`，与 `exp16→19` 补丁及实测一致：含 16 项双端口全相联 `tlb.v`、5 条 TLB 指令、8 个 MMU CSR、三模式翻译、取指旁路与 `mmu_refetch` 串行重取、111 项 `tlb_tb.v` 与 `soc_axi` n1~n72 PASS，并注明未单独开展综合上板；已署名林岳 / 王煜皓 / 高山巴图）。
素材在 `prj6/exp19/`。
