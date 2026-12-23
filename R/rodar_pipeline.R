# ==============================================================================
# MPI-PNAD: execução do pipeline completo
#
# Para configurar uma execução, edite config/pipeline.yml, e não este arquivo.
# ==============================================================================

source(here::here('R', 'orquestrador', '00_orquestrador.R'), encoding = 'UTF-8')

cfg <- ler_config()
mostrar_configuracao(cfg)
executar_pipeline(cfg)
