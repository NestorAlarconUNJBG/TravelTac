import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  AudioLines,
  BarChart3,
  Eye,
  LoaderCircle,
  RefreshCw,
  Star,
} from 'lucide-react';
import { getUsageReport } from './usageService';

const PERIODS = [
  [7, 'Últimos 7 días'],
  [30, 'Últimos 30 días'],
  [90, 'Últimos 90 días'],
];

const formatCount = (value) => new Intl.NumberFormat('es-PE').format(value);

const RankingList = ({ items, metric, icon: Icon }) => {
  const maxCount = Math.max(1, ...items.map((item) => Number(item.total_count) || 0));

  if (!items.length) {
    return (
      <div className="usage-empty">
        <Icon size={22} />
        <p>Aún no hay actividad registrada en este período.</p>
      </div>
    );
  }

  return (
    <ol className="usage-ranking">
      {items.slice(0, 10).map((item, index) => {
        const total = Number(item.total_count) || 0;
        const label = metric === 'vistas' ? item.poi_name : item.item_name;
        const detail = metric === 'vistas'
          ? 'Vistas'
          : `En ${item.poi_name || 'Atractivo sin nombre'}`;

        return (
          <li className="usage-ranking-row" key={`${metric}-${item.item_id}`}>
            <span className="usage-rank">{index + 1}</span>
            <div className="usage-ranking-info">
              <div className="usage-ranking-label">
                <strong>{label || 'Sin nombre'}</strong>
                <span>{detail}</span>
              </div>
              <div
                className="usage-bar-track"
                role="img"
                aria-label={`${formatCount(total)} ${metric === 'vistas' ? 'vistas' : 'reproducciones'}`}
              >
                <span style={{ width: `${(total / maxCount) * 100}%` }} />
              </div>
            </div>
            <strong className="usage-total">{formatCount(total)}</strong>
          </li>
        );
      })}
    </ol>
  );
};

export const UsageReportsPage = () => {
  const [days, setDays] = useState(30);
  const [rows, setRows] = useState([]);
  const [isLoading, setIsLoading] = useState(true);
  const [errorMessage, setErrorMessage] = useState('');

  const loadReport = useCallback(async () => {
    setIsLoading(true);
    setErrorMessage('');
    try {
      setRows(await getUsageReport(days));
    } catch (error) {
      setErrorMessage(error.message || 'No se pudieron cargar las estadísticas.');
    } finally {
      setIsLoading(false);
    }
  }, [days]);

  useEffect(() => {
    loadReport();
  }, [loadReport]);

  const { poiRankings, audioRankings, totalViews, totalAudioPlays } = useMemo(() => {
    const views = rows
      .filter((row) => row.tipo === 'vistas')
      .sort((a, b) => Number(b.total_count) - Number(a.total_count));
    const audio = rows
      .filter((row) => row.tipo === 'audioguias')
      .sort((a, b) => Number(b.total_count) - Number(a.total_count));

    return {
      poiRankings: views,
      audioRankings: audio,
      totalViews: views.reduce((sum, item) => sum + (Number(item.total_count) || 0), 0),
      totalAudioPlays: audio.reduce((sum, item) => sum + (Number(item.total_count) || 0), 0),
    };
  }, [rows]);

  return (
    <section className="usage-page" aria-labelledby="usage-title">
      <header className="usage-header">
        <div>
          <p className="audit-eyebrow">ANÁLISIS DE INTERACCIÓN</p>
          <h1 id="usage-title">Reportes de uso</h1>
          <p>Consulta los atractivos más visitados y las audioguías más reproducidas.</p>
        </div>
        <label className="usage-period">
          <span>Período</span>
          <select
            value={days}
            onChange={(event) => setDays(Number(event.target.value))}
            aria-label="Período del reporte"
          >
            {PERIODS.map(([value, label]) => (
              <option key={value} value={value}>{label}</option>
            ))}
          </select>
        </label>
      </header>

      {errorMessage && (
        <div className="feedback-message feedback-error" role="alert">
          {errorMessage}
          <button className="usage-retry" type="button" onClick={loadReport}>
            Reintentar
          </button>
        </div>
      )}

      <div className="usage-summary">
        <article className="usage-summary-card">
          <span className="usage-summary-icon"><Eye size={21} /></span>
          <div>
            <span>Consultas a atractivos</span>
            <strong>{isLoading ? '—' : formatCount(totalViews)}</strong>
          </div>
        </article>
        <article className="usage-summary-card">
          <span className="usage-summary-icon"><AudioLines size={21} /></span>
          <div>
            <span>Reproducciones de audio</span>
            <strong>{isLoading ? '—' : formatCount(totalAudioPlays)}</strong>
          </div>
        </article>
        <article className="usage-summary-card">
          <span className="usage-summary-icon"><BarChart3 size={21} /></span>
          <div>
            <span>Elementos con actividad</span>
            <strong>{isLoading ? '—' : formatCount(poiRankings.length + audioRankings.length)}</strong>
          </div>
        </article>
      </div>

      {isLoading ? (
        <div className="audit-empty" role="status">
          <LoaderCircle size={22} className="audit-spinner" />
          Cargando estadísticas...
        </div>
      ) : !errorMessage && (
        <div className="usage-rankings">
          <section className="usage-panel" aria-labelledby="usage-pois-title">
            <div className="usage-panel-heading">
              <span><Eye size={19} /></span>
              <div>
                <h2 id="usage-pois-title">Atractivos más consultados</h2>
                <p>Vistas acumuladas por atractivo</p>
              </div>
            </div>
            <RankingList items={poiRankings} metric="vistas" icon={Eye} />
          </section>

          <section className="usage-panel" aria-labelledby="usage-audio-title">
            <div className="usage-panel-heading">
              <span><AudioLines size={19} /></span>
              <div>
                <h2 id="usage-audio-title">Audioguías más reproducidas</h2>
                <p>Reproducciones agrupadas por archivo de audio</p>
              </div>
            </div>
            <RankingList items={audioRankings} metric="audioguias" icon={Star} />
          </section>
        </div>
      )}

      <div className="usage-footer">
        <RefreshCw size={14} />
        <span>Los datos se registran al abrir un atractivo e iniciar su audioguía.</span>
      </div>
    </section>
  );
};
