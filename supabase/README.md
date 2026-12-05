# Supabase

ملفات `migrations/` تنطبق بالترتيب وهي نفس اللي منطبق على المشروع `ntsofsyskrftlmqruyrh`:

| الملف | شنو يسوي |
|---|---|
| `20261205200000_schema.sql` | الأنواع والجداول والفهارس |
| `20261205200100_logic.sql` | triggers: إنشاء البروفايل، النقاط، تقييم المكان، حماية الحجوزات، `create_trip()` |
| `20261205200200_rls.sql` | سياسات الصلاحيات + مخزن `review-media` |
| `20261205200300_seed_places.sql` | 6 أماكن أولية ببغداد |
| `20261205200400_harden.sql` | منع استدعاء دوال الـ triggers من الـ API، فهارس إضافية |

لمشروع جديد (Supabase CLI):

```bash
supabase link --project-ref <ref>
```
```bash
supabase db push
```
