import React, { useCallback, useEffect, useState } from 'react';
import {
  Check,
  ChevronLeft,
  ChevronRight,
  LoaderCircle,
  MessageSquareText,
  RefreshCw,
  Star,
  ThumbsDown,
  ThumbsUp,
  Trash2,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { deleteReview, listReviews, moderateReview } from './reviewService';

const PAGE_SIZE = 20;

const FILTERS = [
  ['', 'Todas'],
  ['pendiente', 'Pendientes'],
  ['aprobada', 'Aprobadas'],
  ['rechazada', 'Rechazadas'],
];

const STATUS_LABELS = {
  pendiente: 'Pendiente',
  aprobada: 'Aprobada',
  rechazada: 'Rechazada',
};

const formatDate = (value) => {
  if (!value) return 'Fecha no disponible';
  return new Intl.DateTimeFormat('es-PE', {
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(new Date(value));
};

const getPoiName = (review) => {
  const poi = review.puntos_interes;
  if (Array.isArray(poi)) return poi[0]?.nombre || `Punto #${review.poi_id}`;
  return poi?.nombre || `Punto #${review.poi_id}`;
};

export const ReviewsPage = () => {
  const { adminProfile } = useAuth();
  const [reviews, setReviews] = useState([]);
  const [totalCount, setTotalCount] = useState(0);
  const [status, setStatus] = useState('pendiente');
  const [page, setPage] = useState(0);
  const [isLoading, setIsLoading] = useState(true);
  const [activeAction, setActiveAction] = useState(null);
  const [errorMessage, setErrorMessage] = useState('');
  const [successMessage, setSuccessMessage] = useState('');

  const loadReviews = useCallback(async () => {
    setIsLoading(true);
    setErrorMessage('');
    try {
      const result = await listReviews({ status, page, pageSize: PAGE_SIZE });
      setReviews(result.reviews);
      setTotalCount(result.totalCount);
    } catch (error) {
      setErrorMessage(error.message || 'No se pudieron cargar las reseñas.');
    } finally {
      setIsLoading(false);
    }
  }, [page, status]);

  useEffect(() => {
    loadReviews();
  }, [loadReviews]);

  const handleFilter = (nextStatus) => {
    setStatus(nextStatus);
    setPage(0);
    setSuccessMessage('');
  };

  const handleModerate = async (review, nextStatus) => {
    setActiveAction(review.id);
    setErrorMessage('');
    setSuccessMessage('');
    try {
      await moderateReview(review.id, nextStatus, adminProfile?.id);
      setSuccessMessage(
        `Reseña ${nextStatus === 'aprobada' ? 'aprobada' : 'rechazada'} correctamente.`,
      );
      if (reviews.length === 1 && page > 0) setPage((current) => current - 1);
      else await loadReviews();
    } catch (error) {
      setErrorMessage(error.message || 'No se pudo moderar la reseña.');
    } finally {
      setActiveAction(null);
    }
  };

  const handleDelete = async (review) => {
    const confirmed = window.confirm(
      `¿Eliminar la reseña de ${review.nombre_autor || 'Visitante'} para ${getPoiName(review)}? Esta acción no se puede deshacer.`,
    );
    if (!confirmed) return;

    setActiveAction(review.id);
    setErrorMessage('');
    setSuccessMessage('');
    try {
      await deleteReview(review.id);
      setSuccessMessage('Reseña eliminada correctamente.');
      if (reviews.length === 1 && page > 0) setPage((current) => current - 1);
      else await loadReviews();
    } catch (error) {
      setErrorMessage(error.message || 'No se pudo eliminar la reseña.');
    } finally {
      setActiveAction(null);
    }
  };

  const pageCount = Math.max(1, Math.ceil(totalCount / PAGE_SIZE));

  return (
    <section className="reviews-page" aria-labelledby="reviews-title">
      <header className="reviews-header">
        <div>
          <p className="audit-eyebrow">MODERACIÓN DE CONTENIDO</p>
          <h1 id="reviews-title">Administrar reseñas</h1>
          <p>Revisa, aprueba o rechaza los comentarios enviados desde la app.</p>
        </div>
        <span className="reviews-header-mark" aria-hidden="true">
          <MessageSquareText size={25} />
        </span>
      </header>

      {errorMessage && (
        <div className="feedback-message feedback-error" role="alert">
          {errorMessage}
        </div>
      )}
      {successMessage && (
        <div className="feedback-message feedback-success" role="status">
          {successMessage}
        </div>
      )}

      <section className="reviews-panel" aria-label="Lista de reseñas">
        <div className="reviews-panel-heading">
          <div>
            <h2>Reseñas recibidas</h2>
            <p>{totalCount} {totalCount === 1 ? 'reseña' : 'reseñas'}</p>
          </div>
          <button
            className="pois-icon-button"
            type="button"
            onClick={loadReviews}
            disabled={isLoading}
            aria-label="Actualizar reseñas"
            title="Actualizar reseñas"
          >
            {isLoading
              ? <LoaderCircle size={18} className="audit-spinner" />
              : <RefreshCw size={18} />}
          </button>
        </div>

        <div className="reviews-filters" role="group" aria-label="Filtrar por estado">
          {FILTERS.map(([value, label]) => (
            <button
              className={`reviews-filter${status === value ? ' active' : ''}`}
              key={value || 'all'}
              type="button"
              aria-pressed={status === value}
              onClick={() => handleFilter(value)}
            >
              {label}
            </button>
          ))}
        </div>

        {isLoading ? (
          <div className="audit-empty" role="status">
            <LoaderCircle size={22} className="audit-spinner" />
            Cargando reseñas...
          </div>
        ) : reviews.length === 0 ? (
          <div className="audit-empty">
            <MessageSquareText size={25} />
            <p>
              {status === 'pendiente'
                ? 'No hay reseñas pendientes de moderación.'
                : 'No hay reseñas que coincidan con este filtro.'}
            </p>
          </div>
        ) : (
          <>
            <div className="reviews-list">
              {reviews.map((review) => {
                const isActing = activeAction === review.id;
                const rating = Number.isInteger(review.calificacion)
                  ? review.calificacion
                  : null;
                const statusLabel = STATUS_LABELS[review.estado_moderacion]
                  || review.estado_moderacion
                  || 'Sin estado';

                return (
                  <article className="review-card" key={review.id}>
                    <div className="review-card-heading">
                      <div className="review-author">
                        <span className="review-avatar" aria-hidden="true">
                          {(review.nombre_autor || 'V').trim().charAt(0).toUpperCase()}
                        </span>
                        <div>
                          <h3>{review.nombre_autor || 'Visitante'}</h3>
                          <p>{getPoiName(review)}</p>
                        </div>
                      </div>
                      <span className={`review-status review-status-${review.estado_moderacion}`}>
                        {statusLabel}
                      </span>
                    </div>

                    <div
                      className="review-rating"
                      role="img"
                      aria-label={rating === null
                        ? 'Reseña sin calificación'
                        : `Calificación ${rating} de 5`}
                    >
                      {Array.from({ length: 5 }, (_, index) => (
                        <Star
                          key={index}
                          size={16}
                          fill={rating !== null && index < rating ? 'currentColor' : 'none'}
                        />
                      ))}
                      <strong>{rating === null ? 'Sin calificación' : `${rating}/5`}</strong>
                    </div>

                    <p className="review-comment">{review.comentario || 'Sin comentario.'}</p>
                    <p className="review-date">{formatDate(review.fecha_creacion)}</p>

                    <div className="review-actions">
                      <button
                        className="review-approve"
                        type="button"
                        onClick={() => handleModerate(review, 'aprobada')}
                        disabled={activeAction !== null || review.estado_moderacion === 'aprobada'}
                      >
                        {isActing
                          ? <LoaderCircle size={15} className="audit-spinner" />
                          : <ThumbsUp size={15} />}
                        Aprobar
                      </button>
                      <button
                        className="review-reject"
                        type="button"
                        onClick={() => handleModerate(review, 'rechazada')}
                        disabled={activeAction !== null || review.estado_moderacion === 'rechazada'}
                      >
                        <ThumbsDown size={15} />
                        Rechazar
                      </button>
                      <button
                        className="review-delete"
                        type="button"
                        onClick={() => handleDelete(review)}
                        disabled={activeAction !== null}
                      >
                        <Trash2 size={15} />
                        Eliminar
                      </button>
                      {review.estado_moderacion === 'aprobada' && (
                        <span className="review-published-note">
                          <Check size={14} /> Visible en la app
                        </span>
                      )}
                    </div>
                  </article>
                );
              })}
            </div>

            <nav className="audit-pagination" aria-label="Paginación de reseñas">
              <span>Página {page + 1} de {pageCount}</span>
              <div>
                <button
                  type="button"
                  onClick={() => setPage((current) => Math.max(0, current - 1))}
                  disabled={page === 0 || isLoading}
                  aria-label="Página anterior"
                >
                  <ChevronLeft size={18} />
                  Anterior
                </button>
                <button
                  type="button"
                  onClick={() => setPage((current) => Math.min(pageCount - 1, current + 1))}
                  disabled={page >= pageCount - 1 || isLoading}
                  aria-label="Página siguiente"
                >
                  Siguiente
                  <ChevronRight size={18} />
                </button>
              </div>
            </nav>
          </>
        )}
      </section>
    </section>
  );
};
