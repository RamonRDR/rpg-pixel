// Tabelas de progressão do herói e dos monstros. Ajuste o balanceamento aqui.

export interface HeroStats {
  level: number;
  maxHp: number;
  attack: number;
  speed: number;
}

/** XP necessário para sair do nível `level` para o próximo. */
export function xpToNext(level: number): number {
  return Math.floor(10 * Math.pow(level, 1.5));
}

export function statsForLevel(level: number): HeroStats {
  return {
    level,
    maxHp: 20 + (level - 1) * 5,
    attack: 3 + (level - 1) * 2,
    speed: 90 + (level - 1) * 3,
  };
}

export interface MonsterType {
  key: string; // nome da textura
  name: string;
  hp: number;
  attack: number;
  speed: number;
  xp: number;
  aggroRange: number;
}

export const MONSTERS: Record<string, MonsterType> = {
  slime: { key: 'slime', name: 'Slime', hp: 6, attack: 2, speed: 40, xp: 3, aggroRange: 90 },
  bat: { key: 'bat', name: 'Morcego', hp: 4, attack: 3, speed: 70, xp: 5, aggroRange: 120 },
};
