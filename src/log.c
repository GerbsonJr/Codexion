/* ************************************************************************** */
/*                                                                            */
/*                                                        :::      ::::::::   */
/*   log.c                                              :+:      :+:    :+:   */
/*                                                    +:+ +:+         +:+     */
/*   By: gmateus- <gmateus@student.42lisboa.com>    +#+  +:+       +#+        */
/*                                                +#+#+#+#+#+   +#+           */
/*   Created: 2026/11/18 14:50:54 by gmateus-          #+#    #+#             */
/*   Updated: 2026/11/18 14:50:54 by gmateus-         ###   ########.fr       */
/*                                                                            */
/* ************************************************************************** */

#include "codexion.h"

void	log_state(t_coder *c, const char *msg)
{
	char	buf[96];
	int		len;

	pthread_mutex_lock(&c->sim->log_lock);
	if (!c->sim->stop)
	{
		len = build_line(buf, get_time_ms() - c->sim->start, c->id, msg);
		if (write(1, buf, len) < 0)
			c->sim->stop = 1;
	}
	pthread_mutex_unlock(&c->sim->log_lock);
}

void	log_compile(t_coder *c)
{
	char	buf[288];
	long	ts;
	int		len;

	pthread_mutex_lock(&c->sim->log_lock);
	if (!c->sim->stop)
	{
		ts = get_time_ms() - c->sim->start;
		len = build_line(buf, ts, c->id, "has taken a dongle");
		len += build_line(buf + len, ts, c->id, "has taken a dongle");
		len += build_line(buf + len, ts, c->id, "is compiling");
		if (write(1, buf, len) < 0)
			c->sim->stop = 1;
	}
	pthread_mutex_unlock(&c->sim->log_lock);
}

void	log_burnout(t_coder *c)
{
	char	buf[96];
	int		len;

	pthread_mutex_lock(&c->sim->log_lock);
	if (!c->sim->stop)
	{
		c->sim->stop = 1;
		len = build_line(buf, get_time_ms() - c->sim->start, c->id,
				"burned out");
		len = write(1, buf, len);
		(void)len;
	}
	pthread_mutex_unlock(&c->sim->log_lock);
}

int	is_stopped(t_sim *s)
{
	int	res;

	pthread_mutex_lock(&s->log_lock);
	res = s->stop;
	pthread_mutex_unlock(&s->log_lock);
	return (res);
}

void	stop_sim(t_sim *s)
{
	pthread_mutex_lock(&s->log_lock);
	s->stop = 1;
	pthread_mutex_unlock(&s->log_lock);
	wake_all(s);
}
