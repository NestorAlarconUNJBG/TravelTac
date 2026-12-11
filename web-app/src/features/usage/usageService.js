import { supabase } from '../../config/supabaseClient';

export const getUsageReport = async (days) => {
  const { data, error } = await supabase.rpc('traveltac_reporte_uso', {
    p_dias: days,
  });

  if (error) throw error;
  return data || [];
};
