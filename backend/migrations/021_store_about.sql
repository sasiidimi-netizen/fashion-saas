alter table stores add column about text not null default '' check (length(about)<=5000);
