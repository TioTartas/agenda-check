// Hora de pared en [zona] en ese instante, en un DateTime UTC. Null si no se
// puede saber (en Android no se usa).
DateTime? horaEnZona(String zona, DateTime instante) => null;

// Con true, el navegador pide confirmación antes de recargar o cerrar.
void avisarAlSalir(bool avisar) {}
