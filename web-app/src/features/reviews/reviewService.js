import { supabase } from '../../config/supabaseClient';

const REVIEW_FIELDS = [
  'id',
  'poi_id',
  'nombre_autor',
  'calificacion',
  'comentario',
  'estado_moderacion',
  'moderado_por',
  'fecha_creacion',
  'puntos_interes(nombre)',
].join(', ');

const MODERATION_STATES = new Set(['pendiente', 'aprobada', 'rechazada']);

export const listReviews = async ({ status, page, pageSize }) => {
  let query = supabase
    .from('resenas')
    .select(REVIEW_FIELDS, { count: 'exact' })
    .order('fecha_creacion', { ascending: false })
    .order('id', { ascending: false })
    .range(page * pageSize, ((page + 1) * pageSize) - 1);

  if (status) query = query.eq('estado_moderacion', status);

  const { data, count, error } = await query;
  if (error) throw error;
  return { reviews: data || [], totalCount: count || 0 };
};

export const moderateReview = async (id, status, adminId) => {
  if (!MODERATION_STATES.has(status) || status === 'pendiente') {
    throw new Error('El estado de moderación solicitado no es válido.');
  }
  if (!adminId) {
    throw new Error('No se pudo identificar al administrador que modera.');
  }

  const { data, error } = await supabase
    .from('resenas')
    .update({ estado_moderacion: status, moderado_por: adminId })
    .eq('id', id)
    .select('id')
    .maybeSingle();

  if (error) throw error;
  if (!data) {
    throw new Error('La reseña no existe o no tienes permiso para moderarla.');
  }
};

export const deleteReview = async (id) => {
  const { data, error } = await supabase
    .from('resenas')
    .delete()
    .eq('id', id)
    .select('id')
    .maybeSingle();

  if (error) throw error;
  if (!data) {
    throw new Error('La reseña no existe o no tienes permiso para eliminarla.');
  }
};
