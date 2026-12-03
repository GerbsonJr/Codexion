/* ************************************************************************** */
/*                                                                            */
/*                                                        :::      ::::::::   */
/*   request.c                                          :+:      :+:    :+:   */
/*                                                    +:+ +:+         +:+     */
/*   By: gmateus- <gmateus@student.42lisboa.com>    +#+  +:+       +#+        */
/*                                                +#+#+#+#+#+   +#+           */
/*   Created: 2026/11/18 14:50:54 by gmateus-          #+#    #+#             */
/*   Updated: 2026/11/18 14:50:54 by gmateus-         ###   ########.fr       */
/*                                                                            */
/* ************************************************************************** */

#include "codexion.h"

static long	next_seq(t_sim *s)
{
	long	seq;

	pthread_mutex_lock(&s->seq_lock);
	s->seq++;
	seq = s->seq;
	pthread_mutex_unlock(&s->seq_lock);
	return (seq);
}

static void	push_one(t_dongle *d, t_req r)
{
	pthread_mutex_lock(&d->lock);
	heap_push(&d->queue, r);
	pthread_mutex_unlock(&d->lock);
}

void	push_requests(t_coder *c)
{
	t_req	r;

	r.id = c->id;
	if (c->sim->cfg.policy == EDF)
		r.key = c->last_start + c->sim->cfg.burnout;
	else
		r.key = next_seq(c->sim);
	push_one(c->first, r);
	push_one(c->second, r);
}
