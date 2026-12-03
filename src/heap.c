/* ************************************************************************** */
/*                                                                            */
/*                                                        :::      ::::::::   */
/*   heap.c                                             :+:      :+:    :+:   */
/*                                                    +:+ +:+         +:+     */
/*   By: gmateus- <gmateus@student.42lisboa.com>    +#+  +:+       +#+        */
/*                                                +#+#+#+#+#+   +#+           */
/*   Created: 2026/11/18 14:50:54 by gmateus-          #+#    #+#             */
/*   Updated: 2026/11/18 14:50:54 by gmateus-         ###   ########.fr       */
/*                                                                            */
/* ************************************************************************** */

#include "codexion.h"

/*
** Priority order of the queues (smaller = served first).
** Different keys: smaller key wins (fifo: arrival number,
** edf: burnout deadline).
** EDF tie-breaker (equal deadlines): LOWER coder_id wins.
*/
int	req_less(const t_req *a, const t_req *b)
{
	if (a->key != b->key)
		return (a->key < b->key);
	return (a->id < b->id);
}

int	heap_init(t_heap *h, int cap)
{
	h->size = 0;
	h->cap = cap;
	h->data = malloc(sizeof(t_req) * cap);
	return (h->data == NULL);
}

void	heap_push(t_heap *h, t_req r)
{
	if (h->size >= h->cap)
		return ;
	h->data[h->size] = r;
	sift_up(h, h->size);
	h->size++;
}

t_req	heap_pop(t_heap *h)
{
	t_req	top;

	top = h->data[0];
	h->size--;
	h->data[0] = h->data[h->size];
	sift_down(h, 0);
	return (top);
}
